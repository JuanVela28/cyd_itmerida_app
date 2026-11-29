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
        const secret = Deno.env.get("SUPABASE_SERVICE_ROLE_KEY");

        if (!url || !secret) {
            return jsonResponse(
                { error: "Configuración del servidor incompleta." },
                500,
            );
        }

        const admin = createClient(url, secret, {
            auth: {
                autoRefreshToken: false,
                persistSession: false,
            },
        });

        // Authenticate the user requesting the modification.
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

        // Verify administrative permissions from the database.
        const { data: actor, error: actorError } = await admin
            .from("profiles")
            .select("role")
            .eq("id", authData.user.id)
            .single();

        if (actorError || actor?.role !== "admin") {
            return jsonResponse(
                { error: "No tienes permisos para editar usuarios." },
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
        const fullName = String(body.fullName ?? "").trim();
        const department = String(body.department ?? "").trim();
        const role = String(body.role ?? "").trim();

        const validRoles = [
            "admin",
            "requester",
            "secretary",
            "staff",
        ];

        const uuidRegex =
            /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i;

        if (
            !uuidRegex.test(userId) ||
            fullName.length < 3 ||
            fullName.length > 150 ||
            department.length < 2 ||
            department.length > 150 ||
            !validRoles.includes(role)
        ) {
            return jsonResponse(
                { error: "Revisa los datos del usuario." },
                400,
            );
        }

        // Ensure the target profile exists.
        const { data: target, error: targetError } = await admin
            .from("profiles")
            .select("id, role")
            .eq("id", userId)
            .maybeSingle();

        if (targetError) {
            return jsonResponse(
                { error: "No se pudo consultar el usuario." },
                500,
            );
        }

        if (!target) {
            return jsonResponse(
                { error: "El usuario no existe." },
                404,
            );
        }

        // Prevent accidental loss of administrative access.
        if (target.role === "admin" && role !== "admin") {
            return jsonResponse(
                {
                    error: "No se puede retirar el rol de administrador " +
                        "desde este formulario.",
                },
                403,
            );
        }

        if (userId === authData.user.id && role !== target.role) {
            return jsonResponse(
                { error: "No puedes modificar tu propio rol." },
                403,
            );
        }

        // Update only permitted institutional profile fields.
        const { data: updated, error: updateError } = await admin
            .from("profiles")
            .update({
                full_name: fullName,
                department: department,
                role: role,
            })
            .eq("id", userId)
            .select("id, full_name, department, role")
            .single();

        if (updateError) {
            console.error("User update error:", updateError);

            return jsonResponse(
                { error: "No se pudieron guardar los cambios." },
                500,
            );
        }

        return jsonResponse({
            success: true,
            message: "Usuario actualizado correctamente.",
            user: updated,
        });
    } catch (error) {
        console.error("Unexpected update error:", error);

        return jsonResponse(
            { error: "Error interno al actualizar el usuario." },
            500,
        );
    }
});
