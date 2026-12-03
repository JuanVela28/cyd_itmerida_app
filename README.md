# CyD ITMérida

Aplicación móvil desarrollada para el Departamento de Comunicación y Difusión del Instituto Tecnológico de Mérida. Su objetivo es centralizar las solicitudes de servicios institucionales, facilitar su seguimiento y organizar las actividades del departamento.

## Funcionalidades principales

- Inicio de sesión con cuentas institucionales y acceso según el rol del usuario.
- Registro de solicitudes con uno o varios servicios, como diseño, fotografía, video y cobertura de eventos.
- Consulta del estado de las solicitudes: pendiente, en revisión, atendida, rechazada o cancelada.
- Gestión de archivos adjuntos en formato PDF, XLS y XLSX, con un máximo de 10 MB por archivo y restricciones según su categoría.
- Agenda institucional para programar, consultar, reprogramar y cancelar actividades.
- Gestión de usuarios e historial de movimientos.
- Feedback de Comunicación y Difusión asociado a cada solicitud. Los solicitantes pueden consultar los comentarios, pero no responderlos.
- Notificaciones internas y push, con contador de avisos no leídos y opciones para marcarlos como leídos o eliminarlos.

## Roles del sistema

| Rol              | Funciones                                                                                                                                |
| ---------------- | ---------------------------------------------------------------------------------------------------------------------------------------- |
| Administración   | Gestionar solicitudes y usuarios, administrar la agenda, consultar el historial, enviar feedback y solicitar la eliminación de adjuntos. |
| Secretaría       | Consultar solicitudes recibidas, gestionar la agenda, consultar el historial y enviar feedback.                                          |
| Solicitante      | Crear solicitudes, consultar su estado y revisar el feedback recibido.                                                                   |
| Personal (staff) | Consultar la agenda y las actividades institucionales.                                                                                   |

Todos los roles tienen acceso a su propia bandeja de notificaciones.

## ¿Cómo funciona?

1. El usuario inicia sesión y accede al panel correspondiente a su rol.
2. El solicitante registra una actividad, selecciona los servicios, completa sus detalles y agrega los archivos necesarios.
3. Comunicación y Difusión recibe la solicitud y puede gestionarla según los permisos de cada rol.
4. El personal autorizado puede agendar actividades y enviar observaciones mediante el módulo de feedback.
5. El solicitante consulta el avance de su solicitud y recibe los avisos correspondientes.

## Tecnologías utilizadas

- **Flutter y Dart:** desarrollo de la aplicación móvil e interfaz de usuario.
- **Supabase:** autenticación, base de datos PostgreSQL, almacenamiento de archivos y operaciones del backend mediante Edge Functions.
- **Firebase Cloud Messaging (FCM):** envío de notificaciones push en Android.
- **GoRouter:** navegación y control de acceso a pantallas según el rol.

## Estructura del proyecto

```text
lib/
├── core/       # Tema, colores y constantes
├── features/   # Servicios y lógica de los módulos
├── screens/    # Pantallas de la aplicación
├── shared/     # Modelos y widgets reutilizables
├── app.dart    # Configuración y rutas de navegación
└── main.dart   # Punto de entrada de la aplicación
```

## Ejecución local

Se requiere Flutter, el SDK de Android y acceso a los proyectos de Supabase y Firebase correspondientes. Para Android, se debe contar con el archivo `android/app/google-services.json` del proyecto Firebase y con el backend configurado.

Desde la raíz del repositorio, ejecutar:

```bash
flutter pub get
flutter run
```

La aplicación está orientada actualmente a dispositivos Android. Las credenciales privadas del backend deben mantenerse fuera del repositorio.

---
