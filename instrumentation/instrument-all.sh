#!/bin/bash
# =============================================================================
# Instrumentar todos os microsserviços com OpenTelemetry
# Roda uma vez antes de rebuildar as imagens
# =============================================================================

BASE_DIR="${1:-$HOME/tech-challenge-3}"
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"

echo "=========================================="
echo "  Instrumentando microsserviços com OTel"
echo "=========================================="

# --- Python services ---
for SVC in flag-service targeting-service analytics-service; do
    SVC_DIR="${BASE_DIR}/${SVC}"
    if [ ! -d "$SVC_DIR" ]; then
        echo "⚠️  $SVC_DIR nao encontrado, pulando"
        continue
    fi

    echo ""
    echo "🔧 ${SVC} (Python)..."

    # Copiar tracing.py
    cp "${SCRIPT_DIR}/python/tracing.py" "${SVC_DIR}/tracing.py"

    # Copiar requirements atualizado
    REQ_FILE="${SCRIPT_DIR}/python/requirements-${SVC//-service/}.txt"
    if [ -f "$REQ_FILE" ]; then
        cp "$REQ_FILE" "${SVC_DIR}/requirements.txt"
    fi

    # Adicionar instrumentação no app.py
    if grep -q "init_telemetry" "${SVC_DIR}/app.py"; then
        echo "  Ja instrumentado"
    else
        sed -i '1i from tracing import init_telemetry' "${SVC_DIR}/app.py"
        sed -i "/app = Flask(__name__)/a init_telemetry(app, '${SVC}')" "${SVC_DIR}/app.py"
        echo "  ✅ Instrumentado"
    fi
done

# --- Go services ---
for SVC in auth-service evaluation-service; do
    SVC_DIR="${BASE_DIR}/${SVC}"
    if [ ! -d "$SVC_DIR" ]; then
        echo "⚠️  $SVC_DIR nao encontrado, pulando"
        continue
    fi

    echo ""
    echo "🔧 ${SVC} (Go)..."

    # Copiar arquivos
    cp "${SCRIPT_DIR}/go/tracing.go" "${SVC_DIR}/tracing.go"
    cp "${SCRIPT_DIR}/go/middleware.go" "${SVC_DIR}/middleware.go"

    cd "$SVC_DIR"

    # Adicionar deps OTel
    if ! grep -q "opentelemetry" go.mod 2>/dev/null; then
        go get go.opentelemetry.io/otel@v1.24.0
        go get go.opentelemetry.io/otel/sdk@v1.24.0
        go get go.opentelemetry.io/otel/exporters/otlp/otlptrace/otlptracegrpc@v1.24.0
        go get go.opentelemetry.io/contrib/instrumentation/net/http/otelhttp@v0.49.0
        go get google.golang.org/grpc@v1.62.0
        go mod tidy
    fi

    # Adicionar initTelemetry no main.go
    if grep -q "initTelemetry" main.go; then
        echo "  Ja instrumentado"
    else
        sed -i '/func main() {/a\\tshutdownTelemetry := initTelemetry("'"${SVC}"'")\n\tdefer shutdownTelemetry()' main.go
        # Trocar ListenAndServe pra usar otelMiddleware
        sed -i 's/http.ListenAndServe(":"+port, mux)/http.ListenAndServe(":"+port, otelMiddleware(mux))/' main.go
        sed -i 's/http.ListenAndServe(":" + port, mux)/http.ListenAndServe(":"+port, otelMiddleware(mux))/' main.go
        echo "  ✅ Instrumentado"
    fi

    cd - > /dev/null
done

echo ""
echo "=========================================="
echo "  Instrumentacao concluida!"
echo "=========================================="
echo ""
echo "Proximo passo: rebuildar imagens e pushar pro ECR"
echo ""
echo "  cd ${BASE_DIR}"
echo "  aws ecr get-login-password --region us-east-1 | docker login --username AWS --password-stdin 990857982395.dkr.ecr.us-east-1.amazonaws.com"
echo ""
echo "  docker build -t 990857982395.dkr.ecr.us-east-1.amazonaws.com/togglemaster/flag-service:latest flag-service/"
echo "  docker push 990857982395.dkr.ecr.us-east-1.amazonaws.com/togglemaster/flag-service:latest"
echo "  (repetir pra cada serviço)"
