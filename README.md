# ams-term en Blood

Port en curso de ams-term a [Blood](https://github.com/anomalyco/blood) 0.0.19 (pre-alpha; Windows experimental).

| Carpeta | Contenido |
| --- | --- |
| `app/` | La aplicación. Parte de `apps/bterm` de Blood (MIT, ver `app/LICENSE-blood`): no es un port del `ams-app` en Rust |
| `ssh/` | `ams-term-ssh.exe`: nuestro cliente SSH, con `blood-ssh`: terminal, archivos, comandos y túneles |
| `mcp/` | `ams-term-mcp.exe`: servidor MCP (stdio; la app también lo sirve por HTTP): sesiones y snippets guardados y, si lo permites, los terminales abiertos |
| `packaging/` | Instalador de Windows, paquete de Linux y publicación de versiones |
| `dashboard/` | Panel de avance (`gen.py` genera `status.json`) |

La lógica portada vive en librerías independientes, cada una en su propio repositorio, por
defecto en `..\..\blood-libs` (o `BLOOD_LIBS`): `blood-sftp`, `blood-termstream`,
`blood-snippets`, `blood-logtime`, `blood-winshells`, `blood-sessions`, `blood-mcp`, `blood-settings`, `blood-editor`, `blood-update`, `blood-backup`, `blood-edit`, `blood-highlight`, `blood-agent`, `blood-tunnel`, `blood-sessionwatch`, `blood-filesearch`, `blood-backdrop`, `blood-ssh`, `blood-credentials`, `blood-console`, `blood-icons`, `blood-filedrop`, `blood-clicks`, `blood-frost`, `blood-autosuggest` y `blood-frameless`. La app usa
`blood-winshells`, `blood-sessions`, `blood-snippets`, `blood-sftp`, `blood-settings`, `blood-agent`, `blood-termstream`, `blood-tunnel`, `blood-backup`, `blood-sessionwatch`, `blood-backdrop`, `blood-icons`, `blood-update`, `blood-filedrop`, `blood-clicks`, `blood-frost`, `blood-autosuggest` y `blood-frameless`; el editor usa `blood-editor`, `blood-highlight`, `blood-logtime` y `blood-filesearch`.

A la izquierda hay una barra con las shells y las sesiones SSH (cada una con un botón para sus
archivos); Ctrl+B la muestra u oculta. En la paleta de comandos están las shells instaladas y las sesiones SSH guardadas por la versión
Rust (`%APPDATA%\amstech\ams-term\config\sessions.toml`), que se abren con `ams-term-ssh.exe`, nuestro
propio cliente: no usa el `ssh.exe` de Windows. "New Session" y "Manage Saved Sessions" abren el formulario
de una sesión, con prueba de conexión y sin tocar el resto del archivo (deja una copia `.bak`); si hay
una dirección `usuario@host:puerto` en el portapapeles, la rellena. Las contraseñas las guarda Windows
(Administrador de credenciales), en el mismo sitio que la versión Rust. En los formularios, Enter es el botón principal
y Ctrl+Enter el segundo. La clave de cada servidor nuevo se pregunta una vez; "Trusted Servers" las lista y las olvida.
Mientras no tengas ajustes
propios, se usan los de la versión Rust: tema, fuente, fondo, botones, atajos cambiados y demás, y los marcadores de los servidores.
Los atajos de fábrica también son los suyos: Ctrl+K comandos, Ctrl+T y Ctrl+W pestañas, F8 archivos del servidor, Ctrl+Alt+flechas para ir de un panel a otro; Ctrl+C copia si hay algo seleccionado y Ctrl+V pega.
 También están los snippets (`snippets.toml`, o los diez de fábrica).

"Edit File (path on the clipboard)" abre ese archivo en una pestaña con `ams-term-edit.exe` (Ctrl+S
guarda, Ctrl+Q o Ctrl+W sale, Ctrl+F busca, Ctrl+G va a una línea o, en un log, a una hora como `06:55`; Ctrl+L deja solo las líneas con un texto; Ctrl+T sigue el archivo mientras crece). F4 enseña un CSV como tabla, F5 ordena un JSON, Ctrl+/ comenta y Alt+↑/↓ mueve líneas. Los archivos de más de 10 MB se editan por partes. Los archivos comparten sitio, con una pestaña para cada uno; F9 lleva el de delante a un segundo editor al lado y F6 pasa del terminal al editor y vuelve. El menú de los tres puntos mueve juntos por hora los logs abiertos y ajusta las líneas largas. Sus reglas para cada tipo de archivo están en Ajustes, «Editor». «Edit Beside the Terminal...» lo abre en la mitad del terminal actual.

"Files: <sesión>" explora el servidor desde la paleta. Enter en una carpeta la abre; en un archivo
ofrece editarlo, descargarlo (a Descargas), renombrarlo o borrarlo; en la primera fila, subir un archivo,
crear una carpeta o borrar la actual. Los nombres se escriben en un formulario, y
todo borrado pide confirmación. Los archivos se
transfieren en segundo plano, de uno en uno y sin límite de tamaño, con el porcentaje en la cabecera del panel; en la
primera fila se puede cancelar. La ventana sí espera mientras conecta, lista carpetas o borra. Usa la
contraseña o la clave guardadas en la sesión.

«Edit» abre una copia del archivo (hasta 1 MB) junto al terminal, o en una pestaña si no cabe, y la sube cada vez que guardas, mientras el panel siga
abierto. Si alguien lo cambió en el servidor, el primer guardado avisa y el segundo lo sobrescribe. Si un guardado no
llega, la copia se conserva en `%LOCALAPPDATA%\ams-term-blood\remote`.

## Compilar en Linux

En Ubuntu 24.04 o posterior:

```sh
linux/setup.sh                                          # paquetes, clang, wgpu-native, Blood 0.0.19 y las librerías
export BLOOD_CC=clang-19 BLOOD_LIBS=~/blood-port/libs
python3 build.py                                        # los cuatro programas, en esta carpeta
linux/install.sh                                        # para tu usuario, con entrada en el menú (--uninstall la quita)
```

Hace falta un controlador de Vulkan; sin tarjeta gráfica sirve el de `mesa-vulkan-drivers`. Se instala como
`ams-term-blood`, así que puede convivir con la versión Rust. `linux/gui-test.sh` maneja la ventana en una pantalla
virtual, con un perfil y un `sshd` de usar y tirar; GitHub Actions la pasa con cada cambio.

Soltar archivos desde el explorador y el cristal esmerilado solo funcionan en Windows: el toolkit de Blood no los ofrece en Linux. La ventana sin la barra de título del sistema funciona con X11; con Wayland se queda la del sistema.

## Compilar en Windows

Hace falta una copia de Blood 0.0.19 ya construida en `%USERPROFILE%\blood-port\blood`
(o `BLOOD_PORT_ROOT`), con `env.ps1` junto a ella.

```powershell
.\build.ps1          # genera ams-term.exe
.\build.ps1 -Test    # tests de la app
```

Los tests de cada librería se lanzan con `blood test` desde su carpeta.

Todo de una vez (app, librerías, editor de extremo a extremo, servidor MCP, compilación y ventana real):

```powershell
powershell -ExecutionPolicy Bypass -File test-all.ps1          # todo
powershell -ExecutionPolicy Bypass -File test-all.ps1 -NoGui   # sin ocupar el teclado
```

`gui-test.ps1` abre la app con un perfil temporal, la maneja con el teclado y comprueba los archivos en disco. No toques el teclado mientras corre. `gui-links.ps1` pulsa rutas del terminal para abrirlas en el editor y busca ajustes por su nombre. `gui-keys.ps1` comprueba los atajos y lo que se trae de la versión Rust. `gui-window.ps1` mueve, estira y maximiza la ventana por su barra. `gui-panes.ps1` hace lo mismo con escribir en todos los paneles, grabar un terminal y recuperar las pestañas.

`ssh-test/ssh-test.ps1` prueba la app contra un servidor SSH de verdad que arranca en este mismo equipo (solo loopback, claves de usar y tirar): terminal, panel de archivos con el ratón, edición remota, túnel, MCP y reconexión. Necesita Python con `asyncssh`; indícalo con `-Python`. No toca tu `~/.ssh`. `test-all.ps1` lo incluye si encuentra `asyncssh`.

En la app: la barra lateral tiene «Edit a file...» (elige el archivo en la lista, o copia antes su ruta), «Manage sessions» (renombrar, cambiar dirección, favorito, borrar) y la paleta (Ctrl+Shift+P).

En la paleta también están «Manage Snippets...» (renombrar, cambiar el comando, ejecutarlo al pegar o no, borrar),
«Open SSH Tunnel...» abre un túnel con los puertos copiados (`8080:80`, o `8080:db.lan:5432` para una máquina detrás
del servidor) en su propia pestaña; al cerrarla se cierra el túnel. También están
«Import Hosts from ~/.ssh/config», «Import Sessions File...» y «Export Sessions to Downloads». El archivo exportado es
el mismo JSON que usa la versión Rust y no lleva contraseñas. Importar no duplica sesiones y deja una copia `.bak`.

Al arrancar se guarda una copia diaria de la configuración en `%APPDATA%\amstech\ams-term\config\backups` (las 7 últimas,
la misma carpeta que usa la versión Rust). «Restore a Backup...» recupera sesiones o snippets.

Los paneles se mueven desde la paleta: «Move Pane Left/Right/Up/Down» lo cambia por el vecino, «Move Pane to a New Tab»
lo saca a su pestaña y «Join with the Previous Tab» junta dos pestañas. Con el ratón: Ctrl+Alt y arrastrar un panel sobre
otro; cerca de un borde se pone a ese lado y en el centro se intercambian.

La primera vez se abre una guía animada de un minuto; luego está en Settings → About y en la paleta como «Guided Tour».

Si una conexión SSH que estabas usando se corta, se vuelve a abrir sola en el mismo sitio (hasta tres intentos, a los 2, 5 y 12
segundos); la contraseña se pide otra vez. Con R se reconecta a mano. Si un comando largo termina en un terminal que no
tienes delante, la app avisa. Las dos cosas se apagan en Settings.

La app se compila dentro de la copia de Blood porque, como dependencia externa, el comprobador
rechaza en Windows el código C de `pkg/ui/desktop`.

`.\install.ps1` la instala para tu usuario con acceso en el menú Inicio (`-Uninstall` la quita).

Para conectar un asistente, abre «AI Hub» (paleta o barra lateral): copia la configuración para Claude Code, OpenCode o
Cursor, elige el permiso (nada, leer, o leer, escribir y ejecutar) y muestra lo último que han hecho los agentes. El
asistente verá los nombres, usuarios y hosts de tus sesiones, y tus snippets; las claves y contraseñas guardadas no se le
dan. Si le permites leer los terminales, ve todo lo que haya en pantalla, secretos incluidos.

Con acceso completo, el asistente también puede abrir tus sesiones SSH guardadas y mover archivos en sus servidores
(`sftp_*`, solo con clave o `ssh-agent`); con acceso de lectura, solo listar y leer. No sobrescribe archivos sin pedirlo
expresamente y solo borra archivos sueltos o carpetas vacías. Las herramientas `sftp_*` no salen en «Recent activity».

Los tests escriben en `TMPDIR`; `build.ps1` lo apunta a la carpeta temporal de Windows.

## Inicio, carpetas y agentes

- La app arranca en **Home**: escribe para buscar, o `user@host` / `ssh user@host -p 2222` y Enter. Esc pasa al terminal.
- Las sesiones con carpeta se agrupan en la barra lateral.
- El botón derecho pega, o copia si hay algo seleccionado. Con Mayús abre el menú del terminal; en Ajustes («Right Click Pastes») se puede dejar siempre el menú. También hay menú en pestañas, sesiones y panel de archivos. El botón central cierra una pestaña. En Linux funciona con X11, no con Wayland.
- La barra lateral y el panel de archivos se ensanchan arrastrando su borde, y en Ajustes se cambian de lado.
- Hay ocho juegos de iconos. Los seis de píxeles son los de la versión Rust: `tools/pixel-art.py` los mete en `app/pixel_art.blood`.
- **Agent access** (barra lateral) está apagado por defecto. Alterna entre apagado, solo lectura y completo. Encendido, escucha solo en `127.0.0.1` y escribe el puerto y el token en `%APPDATA%\ams-term-blood\runtime.json`. En modo completo, cualquier proceso de tu usuario que lea ese archivo puede escribir en tus terminales.
- Los agentes pueden listar terminales, leer pantalla e historial, escribir, ejecutar un comando y esperar su resultado (`exec`), esperar un texto (`wait`), y abrir o cerrar consolas. Rutas en el README de `blood-agent`.
- **MCP por HTTP**: con el acceso encendido, la app sirve `http://127.0.0.1:7878/mcp` como la de Rust, con las mismas 19 herramientas y recursos (MCP 2025-03-26 a 2026-07-28, sin sesiones). Usa `agent_port` y `agent_token` del mismo `settings.toml`; si falta el token, lo crea, y si ese archivo no existe lo guarda en `%APPDATA%\ams-term-blood\mcp-token`. Si el puerto está ocupado usa otro libre. La dirección real y el token están en `%APPDATA%\ams-term-blood\mcp.json` mientras funciona, y **AI Hub > Copy setup over HTTP** copia la configuración. El token hace falta siempre y no caduca: trátalo como una contraseña.
- `mcp-http-test.py CARPETA` prueba ese servidor con la app compilada: todas las herramientas, token, solo lectura y clientes lentos. Usa un perfil y un servidor SSH de usar y tirar; necesita `asyncssh` y que no toques el equipo un minuto.
- El botón ≡ de una sesión abre sus archivos en un panel a la derecha; ✕ lo cierra.
- «Layout: Two Columns», «Two Rows» y «Grid of Four» ordenan los terminales de la pestaña y abren los que falten. Al dividir uno de un servidor, la mitad nueva sigue en él.
- El editor abre cada archivo en la línea en la que se dejó.
- Los archivos se arrastran desde el Explorador: sobre el panel de un servidor se suben a esa carpeta; en otro sitio se abren en el editor.

## Publicar una versión

Las descargas están en [ams-term-blood-releases](https://github.com/msalexms/ams-term-blood-releases), un repositorio público sin código.
La app pregunta allí si hay una versión nueva al arrancar (se puede quitar en Ajustes) o con «Check for Updates».

1. Sube `VERSION_TRIPLE` y `VERSION` en `app/args.blood` y añade su sección a `CHANGELOG.md`: son las notas que verá la gente.
2. En Windows, `python packaging/package.py pack` deja el instalador en `dist/`. Hace falta Inno Setup 6.
3. Lanza el flujo `package` de GitHub Actions: compila el paquete de Linux y lo prueba sin las librerías de compilar y en Debian 13. Descarga su `.tar.gz` a `dist/`.
4. `python packaging/package.py publish` publica los dos con sus sumas SHA-256.
