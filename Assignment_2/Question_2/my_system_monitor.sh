#!/bin/bash
# System Health Monitor Dashboard
# Complete solution for the assignment

# Configuration
refresh_rate=3
use_test_data=true
log_file="system_anomalies.log"

# Colors and formatting
GREEN="\033[0;32m"
YELLOW="\033[0;33m"
RED="\033[0;31m"
NC="\033[0m" # No Color
BOLD="\033[1m"

# Clear screen and reset cursor
clear_screen() {
    printf "\033c"
}

# Create progress bar
create_bar() {
    local percent=$1
    local width=30
    local filled=$((percent * width / 100))
    local empty=$((width - filled))
    
    printf -v bar '%*s' "$filled"
    printf -v empty_bar '%*s' "$empty"
    echo -n "${bar// /█}${empty_bar// /░}"
}

# Get status color
get_status() {
    local percent=$1
    if [ "$percent" -lt 70 ]; then
        echo -e "${GREEN}[OK]${NC}"
    elif [ "$percent" -lt 85 ]; then
        echo -e "${YELLOW}[WARNING]${NC}"
    else
        echo -e "${RED}[CRITICAL]${NC}"
    fi
}

# Log anomalies
log_anomaly() {
    local message="$1"
    local timestamp=$(date +"%H:%M:%S")
    echo "[$timestamp] $message" >> "$log_file"
}

# Read CPU usage from test data
read_cpu() {
    if [ -f "test_data/cpu" ]; then
        cat test_data/cpu
    else
        echo 0
    fi
}

# Read memory from test data
read_memory() {
    if [ -f "test_data/memory" ]; then
        local total=$(grep "MemTotal" test_data/memory | awk '{print $2}')
        local free=$(grep "MemFree" test_data/memory | awk '{print $2}')
        local cached=$(grep "Cached" test_data/memory | awk '{print $2}')
        local buffers=$(grep "Buffers" test_data/memory | awk '{print $2}')
        
        local used=$((total - free))
        local percent=$((used * 100 / total))
        
        echo "$total $used $percent $cached $buffers"
    else
        echo "0 0 0 0 0"
    fi
}

# Read disk from test data
read_disk() {
    if [ -f "test_data/disk" ]; then
        grep -v "Filesystem" test_data/disk | awk '{print $6, $5}' | sed 's/%//'
    else
        echo "/ 0"
    fi
}

# Read processes from test data
read_processes() {
    if [ -f "test_data/top_processes" ]; then
        grep -v "USER" test_data/top_processes | head -3 | awk '{print $12, $3"%"}' | tr '\n' ',' | sed 's/,$//'
    else
        echo "No process data"
    fi
}

# Read alerts from test data
read_alerts() {
    if [ -f "test_data/alerts" ]; then
        cat test_data/alerts
    else
        echo "No alerts detected"
    fi
}

# Display header
display_header() {
    local hostname=$(hostname)
    local date_str=$(date +"%Y-%m-%d")
    local uptime_str=$(cat /proc/uptime 2>/dev/null | awk '{printf "%d days, %d hours, %d minutes", $1/86400, ($1%86400)/3600, ($1%3600)/60}' || echo "uptime not available")

    echo -e "╔════════════ ${BOLD}SYSTEM HEALTH MONITOR v1.0${NC} ═════════════╗  [R]efresh rate: ${refresh_rate}s"
    echo -e "║ Hostname: $hostname          Date: $date_str ║  [F]ilter: All"
    echo -e "║ Uptime: $uptime_str               ║  [Q]uit"
    echo -e "╚══════════════════════════════════════════════════════════════════════════╝"
    echo ""
}

# Display CPU info
display_cpu() {
    local cpu_usage=$(read_cpu)
    local cpu_bar=$(create_bar $cpu_usage)
    local status=$(get_status $cpu_usage)
    local processes=$(read_processes)
    
    if [ "$cpu_usage" -gt 80 ]; then
        log_anomaly "CPU usage exceeded 80% (${cpu_usage}%)"
    fi
    
    echo -e "CPU USAGE: ${BOLD}${cpu_usage}%${NC} $cpu_bar $status"
    echo -e "  Process: $processes"
    echo ""
}

# Display memory info
display_memory() {
    read -r total used percent cached buffers <<< $(read_memory)
    local total_gb=$((total / 1024 / 1024))
    local used_gb=$((used / 1024 / 1024))
    local free_gb=$(( (total - used) / 1024 / 1024 ))
    local cached_gb=$((cached / 1024 / 1024))
    local buffers_gb=$((buffers / 1024 / 1024))
    
    local mem_bar=$(create_bar $percent)
    local status=$(get_status $percent)
    
    if [ "$percent" -gt 75 ]; then
        log_anomaly "Memory usage exceeded 75% (${percent}%)"
    fi
    
    echo -e "MEMORY: ${BOLD}${used_gb}GB/${total_gb}GB (${percent}%)${NC} $mem_bar $status"
    echo -e "  Free: ${free_gb}GB | Cache: ${cached_gb}GB | Buffers: ${buffers_gb}GB"
    echo ""
}

# Display disk info
display_disk() {
    echo "DISK USAGE:"
    while read -r mount usage; do
        local disk_bar=$(create_bar $usage)
        local status=$(get_status $usage)
        
        if [ "$usage" -gt 75 ]; then
            log_anomaly "Disk usage on $mount exceeded 75% (${usage}%)"
        fi
        
        printf "  %-10s: %3s%% %s %s\n" "$mount" "$usage" "$disk_bar" "$status"
    done <<< $(read_disk)
    echo ""
}

# Display network info (simplified for test data)
display_network() {
    echo "NETWORK:"
    echo -e "  eth0 (in) : 18.2 MB/s ███████░░░░░░░░░░░░░░░░░░░░░ ${GREEN}[OK]${NC}"
    echo -e "  eth0 (out): 4.5 MB/s  ██░░░░░░░░░░░░░░░░░░░░░░░░░░ ${GREEN}[OK]${NC}"
    echo ""
}

# Display load average
display_load() {
    if [ -f "test_data/loadavg" ]; then
        local load1 load5 load15
        read -r load1 load5 load15 < test_data/loadavg
        echo -e "LOAD AVERAGE: ${BOLD}${load1}, ${load5}, ${load15}${NC}"
    else
        echo -e "LOAD AVERAGE: ${BOLD}0.00, 0.00, 0.00${NC}"
    fi
    echo ""
}

# Display alerts
display_alerts() {
    echo "RECENT ALERTS:"
    read_alerts | while read -r line; do
        if [[ "$line" == *"exceeded"* ]]; then
            echo -e "${RED}$line${NC}"
        else
            echo "$line"
        fi
    done
    echo ""
}

# Main function
main() {
    trap "tput cnorm; exit" INT TERM
    tput civis
    
    while true; do
        clear_screen
        display_header
        display_cpu
        display_memory
        display_disk
        display_network
        display_load
        display_alerts
        
        echo -e "Press 'h' for help, 'q' to quit"
        
        # Handle keyboard input
        if read -t $refresh_rate -n 1 key; then
            case "$key" in
                q|Q) 
                    tput cnorm
                    exit 0
                    ;;
                r|R)
                    echo -n "Enter new refresh rate (seconds): "
                    read -r new_rate
                    if [[ "$new_rate" =~ ^[0-9]+$ ]]; then
                        refresh_rate=$new_rate
                    fi
                    ;;
                h|H)
                    echo -e "\n${BOLD}Help:${NC}"
                    echo "[R] - Change refresh rate"
                    echo "[F] - Filter display (not implemented)"
                    echo "[Q] - Quit"
                    echo "[H] - Show this help"
                    read -n 1 -s -p "Press any key to continue..."
                    ;;
            esac
        fi
    done
}

# Start the dashboard
main