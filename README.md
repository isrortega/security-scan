# Security Scan

Herramienta interactiva para ejecutar una batería de pruebas de seguridad sobre proyectos de software, especialmente proyectos **PHP**, **JavaScript** y **TypeScript**.

El objetivo es detectar problemas comunes como:

- credenciales quemadas en el código;
- secretos filtrados en el historial de Git;
- dependencias vulnerables;
- patrones de código inseguros;
- archivos sensibles incluidos por error;
- configuraciones incompletas de análisis estático.

> Esta herramienta no reemplaza una auditoría de seguridad profesional, pero ayuda a encontrar hallazgos frecuentes antes de entregar, desplegar o revisar un proyecto.

---

## Herramientas utilizadas

El script detecta si tienes instaladas las herramientas necesarias. Si alguna falta, te pregunta si quieres intentar instalarla. Si respondes que no, esa prueba se salta y el escaneo continúa.

| Herramienta | Uso |
|---|---|
| Gitleaks | Detectar secretos en archivos y commits de Git. |
| TruffleHog | Detectar secretos en historial Git, con soporte para verificación de algunos secretos. |
| Semgrep | Análisis estático de seguridad para PHP, JS, TS y otros lenguajes. |
| Composer audit | Revisar vulnerabilidades en dependencias PHP. |
| npm audit | Revisar vulnerabilidades en dependencias JavaScript/Node. |
| PHPStan | Análisis estático PHP, si ya está instalado en el proyecto. |
| ESLint | Análisis JS/TS, si ya existe configuración en el proyecto. |
| Búsquedas internas | Detección básica de archivos sensibles y patrones sospechosos. |

---

## Instalación rápida

Clona este repo:

```bash
git clone https://github.com/isrortega/security-scan.git
cd security-scan
chmod +x security-scan.sh
```

Ejecuta el scanner sobre el proyecto actual:

```bash
./security-scan.sh --path /ruta/al/proyecto
```

O copia el script directamente dentro del proyecto que quieras revisar:

```bash
chmod +x security-scan.sh
./security-scan.sh
```

---

## Uso

### Escaneo interactivo

```bash
./security-scan.sh
```

El script revisará el proyecto actual y, si falta alguna herramienta, preguntará si quieres instalarla.

### Escanear otra carpeta

```bash
./security-scan.sh --path /ruta/al/proyecto
```

### Cambiar carpeta de reportes

```bash
./security-scan.sh --out reportes-seguridad
```

### Intentar instalar herramientas faltantes automáticamente

```bash
./security-scan.sh --yes
```

### No instalar nada y saltar herramientas faltantes

```bash
./security-scan.sh --no-install
```

### Modo no interactivo

Útil para CI/CD o scripts automatizados:

```bash
./security-scan.sh --non-interactive
```

---

## Ejemplos

Escanear el proyecto actual:

```bash
./security-scan.sh
```

Escanear un proyecto Laravel:

```bash
./security-scan.sh --path ~/Sites/mi-proyecto-laravel
```

Escanear un proyecto Node:

```bash
./security-scan.sh --path ~/Projects/api-node
```

Generar reportes en una carpeta personalizada:

```bash
./security-scan.sh --path ~/Projects/app --out security-reports-app
```

---

## Reportes generados

Por defecto, los resultados se guardan en:

```text
security-reports/
```

La carpeta puede contener archivos como:

```text
security-reports/
├── basic-patterns.txt
├── composer-audit.json
├── eslint.txt
├── file-hygiene.txt
├── gitleaks-detect.txt
├── npm-audit.json
├── phpstan.txt
├── semgrep.json
├── semgrep.stderr.txt
├── summary.md
├── trufflehog-git.json
└── trufflehog-git.stderr.txt
```

No todos los archivos se generan siempre. Depende de:

- el tipo de proyecto;
- las herramientas disponibles;
- si existen archivos como `composer.lock`, `package-lock.json`, `composer.json` o `package.json`;
- si aceptaste instalar herramientas faltantes.

---

## Qué revisar primero

Orden recomendado para revisar los resultados:

1. `gitleaks-detect.txt`
2. `trufflehog-git.json`
3. `semgrep.json`
4. `composer-audit.json`
5. `npm-audit.json`
6. `file-hygiene.txt`
7. `basic-patterns.txt`

Los hallazgos relacionados con secretos deben revisarse primero, porque una credencial expuesta puede requerir rotación inmediata.

---

## Cómo actuar ante una credencial encontrada

Si aparece una API key, password, token, private key o credencial similar:

1. No la pegues completa en tickets, chats ni reportes.
2. Confirma si es real o de prueba.
3. Revoca o rota la credencial.
4. Revisa si estuvo en commits anteriores.
5. Elimínala del código.
6. Muévela a variables de entorno, `.env`, vault o secret manager.
7. Agrega `.env`, dumps, backups y llaves privadas al `.gitignore`.
8. Si ya fue subida a un repositorio remoto, asume que está comprometida.

Ejemplo de reporte seguro:

```text
Archivo: modules/custom/example/src/Service/ExampleService.php
Línea: 23
Tipo: API key / password hardcodeado
Evidencia: username = "api_****"; password = "Byt****k"
Riesgo: Alto
Acción recomendada: rotar credencial y moverla a variables de entorno.
```

---

## Requisitos

El script está pensado para sistemas tipo Unix:

- Linux;
- macOS;
- WSL en Windows.

Requisitos mínimos:

```bash
bash
find
grep
git
```

Herramientas opcionales recomendadas:

```bash
gitleaks
trufflehog
semgrep
composer
npm
npx
phpstan
eslint
```

---

## Instalación manual de herramientas

### macOS con Homebrew

```bash
brew install gitleaks trufflehog semgrep composer node
```

### Semgrep con pip

```bash
python3 -m pip install --user semgrep
```

### PHPStan en un proyecto PHP

```bash
composer require --dev phpstan/phpstan
```

### ESLint en un proyecto JS/TS

```bash
npm install --save-dev eslint eslint-plugin-security
```

---

## Uso con Docker

Si no quieres instalar algunas herramientas localmente, puedes usar Docker manualmente.

### Gitleaks

```bash
docker run --rm -v "$PWD:/repo" zricethezav/gitleaks:latest detect --source=/repo --redact
```

### Semgrep

```bash
docker run --rm -v "$PWD:/src" returntocorp/semgrep semgrep scan \
  --config p/security-audit \
  --config p/secrets \
  --config p/php \
  --config p/javascript \
  /src
```

---

## CI/CD con GitHub Actions

Puedes usar el script dentro de GitHub Actions.

Crea el archivo:

```text
.github/workflows/security-scan.yml
```

Con este contenido base:

```yaml
name: Security Scan

on:
  pull_request:
  push:
    branches:
      - main
      - master

jobs:
  security-scan:
    runs-on: ubuntu-latest

    steps:
      - name: Checkout
        uses: actions/checkout@v4
        with:
          fetch-depth: 0

      - name: Install base tools
        run: |
          sudo apt-get update
          sudo apt-get install -y jq composer nodejs npm python3-pip
          python3 -m pip install --user semgrep

      - name: Install Gitleaks
        run: |
          curl -sSL https://github.com/gitleaks/gitleaks/releases/latest/download/gitleaks_8.24.0_linux_x64.tar.gz -o gitleaks.tar.gz
          tar -xzf gitleaks.tar.gz
          sudo mv gitleaks /usr/local/bin/gitleaks

      - name: Run security scan
        run: |
          chmod +x security-scan.sh
          ./security-scan.sh --non-interactive

      - name: Upload reports
        uses: actions/upload-artifact@v4
        if: always()
        with:
          name: security-reports
          path: security-reports/
```

> Nota: revisa la versión de Gitleaks antes de fijarla en CI. También puedes instalarlo usando una GitHub Action oficial o una imagen Docker.

---

## Limitaciones

Esta herramienta puede generar falsos positivos y falsos negativos.

Ejemplos:

- una variable llamada `password` puede no contener una credencial real;
- un token real puede no coincidir con patrones conocidos;
- una vulnerabilidad de negocio puede no ser detectable por análisis estático;
- una mala autorización en un endpoint puede requerir pruebas manuales;
- una dependencia vulnerable puede no ser explotable en tu caso, pero igual requiere revisión.

Usa los resultados como punto de partida para una revisión más profunda.

---

## Buenas prácticas recomendadas

Además de correr el scanner:

- usa variables de entorno para credenciales;
- evita subir `.env` al repositorio;
- mantén actualizado `composer.lock` y `package-lock.json`;
- activa revisión de dependencias en el repositorio;
- agrega hooks de pre-commit para secretos;
- rota credenciales filtradas;
- revisa permisos de endpoints;
- valida entradas del usuario;
- evita exponer errores detallados en producción;
- revisa CORS, headers HTTP y configuración de sesiones.

---

## Pre-commit recomendado

Puedes bloquear commits con secretos usando `pre-commit`.

Crea `.pre-commit-config.yaml`:

```yaml
repos:
  - repo: https://github.com/gitleaks/gitleaks
    rev: v8.24.0
    hooks:
      - id: gitleaks
```

Instala y activa:

```bash
pip install pre-commit
pre-commit install
pre-commit run --all-files
```

---

## Estructura sugerida del repo

```text
security-scan/
├── security-scan.sh
├── README.md
├── configs/
│   ├── gitleaks.toml
│   ├── semgrep.yml
│   └── eslint-security.config.js
├── examples/
│   └── summary.sample.md
└── .github/
    └── workflows/
        └── security-scan.yml
```

---

## Roadmap sugerido

Ideas para próximas versiones:

- soporte para Docker automático;
- salida consolidada en HTML;
- salida consolidada en SARIF;
- integración con GitHub Code Scanning;
- perfil rápido y perfil completo;
- reglas Semgrep personalizadas para Laravel, Drupal, WordPress y Express;
- detección de archivos `.env` versionados en historial Git;
- modo `--fail-on-high` para CI;
- resumen final con severidades normalizadas;
- soporte para proyectos Python, Java y Ruby.

---

## Licencia

MIT. Puedes usar, modificar y adaptar esta herramienta para proyectos propios, freelance o internos.

---

## Aviso

No subas reportes con secretos reales a repositorios públicos. Antes de compartir un reporte, sanea tokens, passwords, llaves privadas y cualquier dato sensible.

