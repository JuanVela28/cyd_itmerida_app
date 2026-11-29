import { createClient } from "npm:@supabase/supabase-js@2";

const corsHeaders = {
    "Access-Control-Allow-Origin": "*",
    "Access-Control-Allow-Headers":
        "authorization, x-client-info, apikey, content-type",
    "Access-Control-Allow-Methods": "POST, OPTIONS",
};

function jsonResponse(
    body: Record<string, unknown>,
    status = 200,
): Response {
    return new Response(JSON.stringify(body), {
        status,
        headers: {
            ...corsHeaders,
            "Content-Type": "application/json",
        },
    });
}

Deno.serve(async (req: Request) => {
    if (req.method === "OPTIONS") {
        return new Response(null, { headers: corsHeaders });
    }

    if (req.method !== "POST") {
        return jsonResponse({ error: "Método no permitido." }, 405);
    }

    try {
        const url = Deno.env.get("SUPABASE_URL");
        const serviceKey = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");

        if (!url || !serviceKey) {
            return jsonResponse(
                { error: "Configuración del servidor incompleta." },
                500,
            );
        }

        const admin = createClient(url, serviceKey, {
            auth: {
                autoRefreshToken: false,
                persistSession: false,
            },
        });

        // Authenticate the administrator.
        const authHeader = req.headers.get("Authorization") ?? "";
        const match = authHeader.match(/^Bearer\s+(.+)$/i);

        if (!match) {
            return jsonResponse({ error: "Sesión requerida." }, 401);
        }

        const { data: authData, error: authError } = await admin.auth.getUser(
            match[1],
        );

        if (authError || !authData.user) {
            return jsonResponse({ error: "Sesión inválida." }, 401);
        }

        // Check permissions and account status.
        const { data: actor, error: actorError } = await admin
            .from("profiles")
            .select("role, is_active")
            .eq("id", authData.user.id)
            .single();

        if (
            actorError ||
            actor?.role !== "admin" ||
            actor?.is_active !== true
        ) {
            return jsonResponse(
                { error: "No tienes permisos para administrar usuarios." },
                403,
            );
        }

        let body: Record<string, unknown>;

        try {
            body = await req.json();
        } catch {
            return jsonResponse({ error: "Datos inválidos." }, 400);
        }

        const userId = String(body.userId ?? "").trim();
        const isActive = body.isActive;

        const uuidRegex =
            /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

        if (!uuidRegex.test(userId) || typeof isActive !== "boolean") {
            return jsonResponse(
                { error: "Datos de usuario inválidos." },
                400,
            );
        }

        // Prevent an administrator from disabling their own account.
        if (userId === authData.user.id) {
            return jsonResponse(
                { error: "No puedes cambiar el estado de tu propia cuenta." },
                403,
            );
        }

        const { data: target, error: targetError } = await admin
            .from("profiles")
            .select("id, role, is_active")
            .eq("id", userId)
            .maybeSingle();

        if (targetError) {
            return jsonResponse(
                { error: "No se pudo consultar la cuenta." },
                500,
            );
        }

        if (!target) {
            return jsonResponse({ error: "Usuario no encontrado." }, 404);
        }

        // Do not disable administrative accounts in this first version.
        if (target.role === "admin" && isActive === false) {
            return jsonResponse(
                { error: "No se pueden desactivar cuentas administradoras." },
                403,
            );
        }

        if (target.is_active === isActive) {
            return jsonResponse({
                success: true,
                message: "La cuenta ya tiene el estado solicitado.",
            });
        }

        // Ban blocks new sign-ins; 'none' lifts the ban.
        const banDuration = isActive ? "none" : "876000h";

        const { error: authUpdateError } = await admin.auth.admin
            .updateUserById(userId, {
                ban_duration: banDuration,
            });

        if (authUpdateError) {
            console.error("Auth status update error:", authUpdateError);

            return jsonResponse(
                { error: "No se pudo cambiar el acceso del usuario." },
                500,
            );
        }

        const { error: profileError } = await admin
            .from("profiles")
            .update({ is_active: isActive })
            .eq("id", userId);

        if (profileError) {
            console.error("Profile status update error:", profileError);

            // Try to restore the previous Auth state.
            const previousDuration = target.is_active ? "none" : "876000h";

            const { error: rollbackError } = await admin.auth.admin
                .updateUserById(userId, {
                    ban_duration: previousDuration,
                });

            if (rollbackError) {
                console.error("Rollback error:", rollbackError);
            }

            return jsonResponse(
                {
                    error: "No se pudo completar el cambio. " +
                        "Revisa el estado de la cuenta en Supabase.",
                },
                500,
            );
        }

        return jsonResponse({
            success: true,
            message: isActive
                ? "Usuario reactivado correctamente."
                : "Usuario desactivado correctamente.",
        });
    } catch (error) {
        console.error("Unexpected account status error:", error);

        return jsonResponse(
            { error: "Error interno al cambiar el estado del usuario." },
            500,
        );
    }
});
