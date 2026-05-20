#!/bin/bash
# =============================================================================
# ToggleMaster Fase 4 - Instalação da Stack de Observabilidade
# Execute DEPOIS da infra Fase 3 estar rodando
# =============================================================================
set -e

GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

FASE4_DIR="$(cd "$(dirname "$0")" && pwd)"

echo -e "${GREEN}=========================================="
echo "  ToggleMaster Fase 4 - Observabilidade"
echo -e "==========================================${NC}"

# 1. Namespace
echo -e "${YELLOW}[1/9] Criando namespace monitoring...${NC}"
kubectl create namespace monitoring 2>/dev/null || echo "  Ja existe"

# 2. Helm repos
echo -e "${YELLOW}[2/9] Adicionando repos Helm...${NC}"
helm repo add prometheus-community https://prometheus-community.github.io/helm-charts 2>/dev/null || true
helm repo add grafana https://grafana.github.io/helm-charts 2>/dev/null || true
helm repo add open-telemetry https://open-telemetry.github.io/opentelemetry-helm-charts 2>/dev/null || true
helm repo add datadog https://helm.datadoghq.com 2>/dev/null || true
helm repo update

# 3. Prometheus + Grafana + AlertManager
echo -e "${YELLOW}[3/9] Instalando kube-prometheus-stack...${NC}"
helm upgrade --install monitoring prometheus-community/kube-prometheus-stack \
  -n monitoring -f "${FASE4_DIR}/monitoring/prometheus-values.yaml" \
  --wait --timeout 10m

# 4. Loki
echo -e "${YELLOW}[4/9] Instalando Loki...${NC}"
helm upgrade --install loki grafana/loki \
  -n monitoring -f "${FASE4_DIR}/monitoring/loki-values.yaml" \
  --wait --timeout 5m

# 5. Promtail
echo -e "${YELLOW}[5/9] Instalando Promtail...${NC}"
helm upgrade --install promtail grafana/promtail \
  -n monitoring -f "${FASE4_DIR}/monitoring/promtail-values.yaml" \
  --wait --timeout 5m

# 6. Datadog Agent
echo -e "${YELLOW}[6/9] Instalando Datadog Agent...${NC}"
echo ""
echo -e "${RED}ANTES de continuar, crie o secret do Datadog:${NC}"
echo "  kubectl create secret generic datadog-secret -n monitoring \\"
echo "    --from-literal=api-key=SUA_DATADOG_API_KEY"
echo ""
read -p "Secret do Datadog criado? (s/n) " -n 1 -r
echo
if [[ $REPLY =~ ^[Ss]$ ]]; then
    helm upgrade --install datadog-agent datadog/datadog \
      -n monitoring -f "${FASE4_DIR}/datadog/datadog-values.yaml" \
      --wait --timeout 5m
else
    echo "  Pulando Datadog Agent (instale manualmente depois)"
fi

# 7. OTel Collector
echo -e "${YELLOW}[7/9] Instalando OpenTelemetry Collector...${NC}"
helm upgrade --install otel-collector open-telemetry/opentelemetry-collector \
  -n monitoring -f "${FASE4_DIR}/otel/otel-collector-values.yaml" \
  --wait --timeout 5m

# 8. Alertas + Discord proxy
echo -e "${YELLOW}[8/9] Aplicando alertas e Discord proxy...${NC}"
echo ""
echo -e "${RED}ANTES de continuar, configure o Discord webhook:${NC}"
echo "  1. Crie webhook no Discord (canal > Integrações > Webhooks)"
echo "  2. Gere base64: echo -n 'URL_DO_WEBHOOK' | base64"
echo "  3. Edite alerting/discord-proxy.yaml com o base64"
echo ""
read -p "Discord configurado? (s/n) " -n 1 -r
echo
if [[ $REPLY =~ ^[Ss]$ ]]; then
    kubectl apply -f "${FASE4_DIR}/alerting/discord-proxy.yaml"
fi
kubectl apply -f "${FASE4_DIR}/alerting/prometheus-rules.yaml"

# 9. Self-healing
echo -e "${YELLOW}[9/9] Aplicando Self-Healing...${NC}"
kubectl apply -f "${FASE4_DIR}/self-healing/self-healing.yaml"

# Resultado
echo ""
echo -e "${GREEN}=========================================="
echo "  Instalacao concluida!"
echo -e "==========================================${NC}"
echo ""

GRAFANA_URL=$(kubectl get svc monitoring-grafana -n monitoring -o jsonpath='{.status.loadBalancer.ingress[0].hostname}' 2>/dev/null || echo "PENDENTE")
echo "Grafana: http://${GRAFANA_URL}"
echo "  Login: admin / ToggleMaster2024!"
echo ""
echo "Proximos passos:"
echo "  1. Instrumentar microsserviços (copiar tracing.py/go, atualizar requirements)"
echo "  2. Rebuildar imagens e pushar pro ECR"
echo "  3. Importar dashboard no Grafana (grafana/dashboard-togglemaster.json)"
echo "  4. Criar conta OpsGenie e configurar API key no prometheus-values.yaml"
echo "  5. Testar: rodar simulate-failure.sh"
