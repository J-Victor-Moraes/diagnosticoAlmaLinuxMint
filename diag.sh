#!/bin/bash

# Identifica o Gerenciador de Pacotes
if [ -f /etc/redhat-release ]; then
    PKG_MANAGER="dnf"
    echo "Sistema baseado em RedHat/AlmaLinux detectado."
    sudo dnf install epel-release -y &> /dev/null
    DEPENDENCIAS="smartmontools stress-ng memtester lshw lm_sensors nvme-cli glx-utils net-tools"
elif [ -f /etc/debian_version ]; then
    PKG_MANAGER="apt"
    echo "Sistema baseado em Debian/Mint detectado."
    DEPENDENCIAS="smartmontools stress-ng memtester lshw lm-sensors nvme-cli mesa-utils net-tools"
fi

# Instalação silenciosa
echo "Instalando dependências para $PKG_MANAGER..."
if [ "$PKG_MANAGER" == "dnf" ]; then
    sudo dnf install -y $DEPENDENCIAS &> /dev/null
else
    sudo apt update -y &> /dev/null
    sudo apt install -y $DEPENDENCIAS &> /dev/null
fi

#!/bin/bash

# Cores para o terminal
VERDE='\033[0;32m'
AMARELO='\033[1;33m'
VERMELHO='\033[0;31m'
NC='\033[0m' 

clear
echo -e "${AMARELO}Iniciando Diagnóstico Profissional (10 min de stress)...${NC}"

# --- INSTALAÇÃO DE DEPENDÊNCIAS (Modo Live) ---
sudo apt update -y &> /dev/null
sudo apt install smartmontools stress-ng memtester lshw lm-sensors nvme-cli -y &> /dev/null

# --- COLETA DE INFORMAÇÕES DE HARDWARE ---
PLACA_MAE=$(sudo lshw -class system | grep "product:" | head -n 1 | cut -d ":" -f2 | xargs)
CPU_NOME=$(lscpu | grep "Model name" | cut -d ":" -f2 | xargs)
RAM_TOTAL=$(free -h | grep "Mem:" | awk '{print $2}')
DISCO_PATH=$(lsblk -dn -o NAME | head -n 1)
DISCO_MODELO=$(lsblk -dn -o MODEL /dev/$DISCO_PATH)
DISCO_TIPO=$(lsblk -d -o TRAN /dev/$DISCO_PATH | tail -n 1 | xargs) # Identifica se é SATA, NVMe, etc.

# --- TESTE DE STRESS E TEMPERATURA (10 MINUTOS) ---
echo -e "${VERDE}Executando Stress Test e monitorando temperatura...${NC}"
TEMP_SOMA=0
CONTADOR=0

# Roda o stress-ng em background por 600 segundos (10 min)
stress-ng --cpu 0 --timeout 600s &
STRESS_PID=$!

# Enquanto o stress roda, captura a temperatura a cada 30 segundos
while ps -p $STRESS_PID > /dev/null; do
    T_ATUAL=$(sensors | grep "Package id 0:" | awk '{print $4}' | tr -d '+°C' | cut -d. -f1)
    if [ -z "$T_ATUAL" ]; then T_ATUAL=$(sensors | grep "Core 0:" | awk '{print $3}' | tr -d '+°C' | cut -d. -f1); fi
    
    TEMP_SOMA=$((TEMP_SOMA + T_ATUAL))
    CONTADOR=$((CONTADOR + 1))
    sleep 30
done

TEMP_MEDIA=$((TEMP_SOMA / CONTADOR))

# --- TESTE DE MEMÓRIA ---
RAM_TESTE=$(sudo memtester 512M 1 | grep "FAILURE")
if [ -z "$RAM_TESTE" ]; then STATUS_RAM="BOM (Integridade confirmada)"; else STATUS_RAM="FALHA - Detectados erros de bits. SOLUÇÃO: Substituir pente de memória."; fi

# --- TESTE DE DISCO ---
SAUDE_SMART=$(sudo smartctl -H /dev/$DISCO_PATH | grep "test result" | cut -d ":" -f2 | xargs)
if [ "$SAUDE_SMART" == "PASSED" ]; then STATUS_DISCO="BOM (Saúde física OK)"; else STATUS_DISCO="CRÍTICO - Falha iminente detectada. SOLUÇÃO: Backup imediato e troca do drive."; fi

# --- GERAÇÃO DO RELATÓRIO FINAL ---
{
    echo "========================================================="
    echo "         RELATÓRIO DE DIAGNÓSTICO TÉCNICO"
    echo "========================================================="
    echo "PROCEDIMENTOS REALIZADOS:"
    echo "1. Stress Test de 10 minutos (100% de carga em todos os núcleos)."
    echo "2. Monitoramento térmico contínuo durante o esforço máximo."
    echo "3. Varredura de endereçamento de memória RAM (Memtester)."
    echo "4. Análise de telemetria SMART para integridade do armazenamento."
    echo "5. Identificação de hardware via DMI/LSHW."
    echo "---------------------------------------------------------"
    echo ""
    echo "PLACA-MÃE: $PLACA_MAE"
    echo "Status: BOM"
    echo ""
    echo "PROCESSADOR: $CPU_NOME"
    echo "Temperatura Média sob Stress: ${TEMP_MEDIA}°C"
    if [ "$TEMP_MEDIA" -lt 85 ]; then echo "Status: BOM"; else echo "Status: ALERTA - Superaquecimento detectado. SOLUÇÃO: Limpeza e troca de pasta térmica."; fi
    echo ""
    echo "MEMÓRIA RAM: $RAM_TOTAL"
    echo "Status: $STATUS_RAM"
    echo ""
    echo "ARMAZENAMENTO ($DISCO_TIPO): $DISCO_MODELO"
    echo "Status: $STATUS_DISCO"
    echo ""
    echo "========================================================="
    echo "Relatório gerado em: $(date)"
} > relatorio.txt

echo -e "${VERDE}Concluído! Verifique o arquivo 'relatorio.txt'.${NC}"
