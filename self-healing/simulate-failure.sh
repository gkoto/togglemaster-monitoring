#!/bin/bash
# =============================================================================
# Simular falha pro video - Dispara o fluxo completo:
# Erro → Grafana alerta → OpsGenie incidente → Discord notificação → Self-healing
# =============================================================================

echo "=========================================="
echo "  Simulacao de Falha - ToggleMaster"
echo "=========================================="
echo ""
echo "Isso vai gerar requisicoes pra um endpoint inexistente do auth-service,"
echo "causando erros 404/500 que disparam o alerta HighErrorRate."
echo ""
echo "O que vai acontecer:"
echo "  1. Grafana mostra taxa de erros subindo"
echo "  2. AlertManager dispara alerta HighErrorRate"
echo "  3. OpsGenie abre incidente P1"
echo "  4. Discord recebe notificacao"
echo "  5. Self-healing faz rollout restart do auth-service"
echo "  6. Self-healing verifica se pods ficaram healthy"
echo ""
read -p "Iniciar simulacao? (s/n) " -n 1 -r
echo

if [[ ! $REPLY =~ ^[Ss]$ ]]; then
    echo "Cancelado."
    exit 0
fi

echo ""
echo "Gerando trafego com erros... (Ctrl+C pra parar)"
echo "Abra o Grafana e o Discord em paralelo pra acompanhar."
echo ""

# Cria pod temporario que gera requisicoes com erro
kubectl run load-test --rm -i --tty \
  --image=busybox \
  --namespace=togglemaster \
  --restart=Never \
  -- sh -c '
    echo "Gerando requisicoes com erro a cada 200ms..."
    while true; do
      wget -q -O- http://auth-service:8001/endpoint-inexistente 2>&1 || true
      wget -q -O- http://auth-service:8001/crash-test 2>&1 || true
      sleep 0.2
    done
  '
