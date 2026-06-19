#!/bin/bash

################################################################################
# VM Health Check Script
# 
# Purpose: Analyzes the health of a Virtual Machine based on:
#          - CPU Utilization
#          - Memory Utilization
#          - Disk Space Utilization
#
# Health Status:
#   - HEALTHY: All parameters are < 60% utilized
#   - NOT HEALTHY: Any parameter is >= 60% utilized
#
# Target OS: Ubuntu
#
# Usage: ./vm_health_check.sh [--verbose] [--threshold <value>] [--explain]
################################################################################

set -o pipefail

# Color codes for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
ORANGE='\033[0;33m'
NC='\033[0m' # No Color

# Default values
THRESHOLD=60
VERBOSE=false
EXPLAIN=false
HEALTH_STATUS="HEALTHY"

# Arrays to store issues for explanation
declare -a HEALTH_ISSUES=()
declare -a HEALTH_RECOMMENDATIONS=()

################################################################################
# Function: Print usage information
################################################################################
usage() {
    cat << EOF
Usage: $0 [OPTIONS]

OPTIONS:
    -h, --help              Display this help message
    -v, --verbose           Enable verbose output with detailed metrics
    -t, --threshold VALUE   Set custom threshold percentage (default: 60)
    -e, --explain           Print explanation for health status

EXAMPLES:
    $0                              # Run with default threshold of 60%
    $0 --verbose                    # Run with detailed output
    $0 --threshold 70               # Run with custom threshold of 70%
    $0 --explain                    # Run with health status explanation
    $0 --verbose --explain          # Combined verbose and explanation
    $0 --threshold 75 --explain     # Custom threshold with explanation

NOTES:
    - Exit code 0: VM is HEALTHY
    - Exit code 1: VM is NOT HEALTHY
    - This script is designed for Ubuntu systems

EOF
    exit 0
}

################################################################################
# Function: Parse command line arguments
################################################################################
parse_arguments() {
    while [[ $# -gt 0 ]]; do
        case $1 in
            -h|--help)
                usage
                ;;
            -v|--verbose)
                VERBOSE=true
                shift
                ;;
            -e|--explain)
                EXPLAIN=true
                shift
                ;;
            -t|--threshold)
                THRESHOLD="$2"
                if ! [[ "$THRESHOLD" =~ ^[0-9]+$ ]] || [ "$THRESHOLD" -lt 0 ] || [ "$THRESHOLD" -gt 100 ]; then
                    echo -e "${RED}Error: Threshold must be a number between 0 and 100${NC}"
                    exit 1
                fi
                shift 2
                ;;
            *)
                echo -e "${RED}Error: Unknown option '$1'${NC}"
                usage
                ;;
        esac
    done
}

################################################################################
# Function: Get CPU utilization percentage (Ubuntu)
################################################################################
get_cpu_utilization() {
    # Use top command available in Ubuntu
    local cpu_usage=$(top -bn1 | grep "Cpu(s)" | sed "s/.*, *\([0-9.]*\)%* id.*/\1/" | awk '{print 100 - $1}')
    
    # Fallback method if top command fails
    if [ -z "$cpu_usage" ] || [ "$cpu_usage" = "100" ]; then
        # Use /proc/stat for more accurate reading
        local cpu_info=$(cat /proc/stat | head -1)
        local user=$(echo $cpu_info | awk '{print $2}')
        local system=$(echo $cpu_info | awk '{print $4}')
        local idle=$(echo $cpu_info | awk '{print $5}')
        local total=$((user + system + idle))
        cpu_usage=$(echo "scale=2; (($user + $system) / $total) * 100" | bc)
    fi
    
    # Round to 2 decimal places
    printf "%.2f" "$cpu_usage"
}

################################################################################
# Function: Get memory utilization percentage (Ubuntu)
################################################################################
get_memory_utilization() {
    # Get total and used memory using free command (standard in Ubuntu)
    local mem_info=$(free | grep Mem)
    local total=$(echo "$mem_info" | awk '{print $2}')
    local used=$(echo "$mem_info" | awk '{print $3}')
    
    # Calculate percentage
    local mem_percentage=$(echo "scale=2; ($used / $total) * 100" | bc)
    
    echo "$mem_percentage"
}

################################################################################
# Function: Get disk utilization percentage (Ubuntu)
################################################################################
get_disk_utilization() {
    # Get disk utilization for root partition (/) using df command
    local disk_usage=$(df -h / | tail -1 | awk '{print $5}' | sed 's/%//')
    
    echo "$disk_usage"
}

################################################################################
# Function: Get available memory in GB
################################################################################
get_available_memory_gb() {
    local mem_info=$(free | grep Mem)
    local available=$(echo "$mem_info" | awk '{print $7}')
    
    # Convert from KB to GB
    echo "scale=2; $available / 1024 / 1024" | bc
}

################################################################################
# Function: Get used memory in GB
################################################################################
get_used_memory_gb() {
    local mem_info=$(free | grep Mem)
    local used=$(echo "$mem_info" | awk '{print $3}')
    
    # Convert from KB to GB
    echo "scale=2; $used / 1024 / 1024" | bc
}

################################################################################
# Function: Get total memory in GB
################################################################################
get_total_memory_gb() {
    local mem_info=$(free | grep Mem)
    local total=$(echo "$mem_info" | awk '{print $2}')
    
    # Convert from KB to GB
    echo "scale=2; $total / 1024 / 1024" | bc
}

################################################################################
# Function: Get used disk space in GB
################################################################################
get_used_disk_gb() {
    df / | tail -1 | awk '{print $3}'
}

################################################################################
# Function: Get total disk space in GB
################################################################################
get_total_disk_gb() {
    df / | tail -1 | awk '{print $2}'
}

################################################################################
# Function: Add health issue to explanation
################################################################################
add_issue() {
    local metric=$1
    local percentage=$2
    local threshold=$3
    
    HEALTH_ISSUES+=("$metric utilization is at $percentage%, which exceeds the threshold of $threshold%")
}

################################################################################
# Function: Add recommendation to explanation
################################################################################
add_recommendation() {
    local recommendation=$1
    HEALTH_RECOMMENDATIONS+=("$recommendation")
}

################################################################################
# Function: Determine health status and build explanation
################################################################################
determine_health_status() {
    local cpu=$1
    local memory=$2
    local disk=$3
    
    # Reset arrays
    HEALTH_ISSUES=()
    HEALTH_RECOMMENDATIONS=()
    
    # Compare each metric with threshold
    if (( $(echo "$cpu >= $THRESHOLD" | bc -l) )); then
        HEALTH_STATUS="NOT HEALTHY"
        add_issue "CPU" "$cpu" "$THRESHOLD"
        add_recommendation "Investigate CPU-intensive processes: Use 'top' or 'ps aux' to identify heavy processes"
        add_recommendation "Consider upgrading VM resources or optimizing application performance"
        add_recommendation "Check for background jobs or cron tasks consuming CPU"
        return 1
    fi
    
    if (( $(echo "$memory >= $THRESHOLD" | bc -l) )); then
        HEALTH_STATUS="NOT HEALTHY"
        add_issue "Memory" "$memory" "$THRESHOLD"
        add_recommendation "Check running processes: Use 'top' or 'free -h' to identify memory hogs"
        add_recommendation "Consider increasing VM RAM allocation"
        add_recommendation "Review application memory requirements and optimize if possible"
        add_recommendation "Enable swap space if not already configured"
        return 1
    fi
    
    if (( $(echo "$disk >= $THRESHOLD" | bc -l) )); then
        HEALTH_STATUS="NOT HEALTHY"
        add_issue "Disk Space" "$disk" "$THRESHOLD"
        add_recommendation "Clean up old log files: Use 'journalctl --vacuum=10d' to clean systemd logs"
        add_recommendation "Remove unused packages: Use 'apt autoremove' and 'apt autoclean'"
        add_recommendation "Find large files: Use 'du -sh /*' to identify disk space consumers"
        add_recommendation "Consider expanding disk volume"
        add_recommendation "Archive old data to external storage"
        return 1
    fi
    
    HEALTH_STATUS="HEALTHY"
    HEALTH_ISSUES=("All system resources are within normal parameters")
    HEALTH_RECOMMENDATIONS=("Continue monitoring system performance" "Schedule regular maintenance checks")
    return 0
}

################################################################################
# Function: Print health report
################################################################################
print_health_report() {
    local cpu=$1
    local memory=$2
    local disk=$3
    
    echo ""
    echo -e "${BLUE}================================${NC}"
    echo -e "${BLUE}   VM HEALTH CHECK REPORT${NC}"
    echo -e "${BLUE}================================${NC}"
    echo ""
    
    # Print CPU metrics
    if (( $(echo "$cpu >= $THRESHOLD" | bc -l) )); then
        echo -e "CPU Utilization:     ${RED}$cpu%${NC} (Threshold: $THRESHOLD%) [ALERT]"
    else
        echo -e "CPU Utilization:     ${GREEN}$cpu%${NC} (Threshold: $THRESHOLD%) [OK]"
    fi
    
    # Print Memory metrics
    if (( $(echo "$memory >= $THRESHOLD" | bc -l) )); then
        echo -e "Memory Utilization:  ${RED}$memory%${NC} (Threshold: $THRESHOLD%) [ALERT]"
    else
        echo -e "Memory Utilization:  ${GREEN}$memory%${NC} (Threshold: $THRESHOLD%) [OK]"
    fi
    
    # Print Disk metrics
    if (( $(echo "$disk >= $THRESHOLD" | bc -l) )); then
        echo -e "Disk Utilization:    ${RED}$disk%${NC} (Threshold: $THRESHOLD%) [ALERT]"
    else
        echo -e "Disk Utilization:    ${GREEN}$disk%${NC} (Threshold: $THRESHOLD%) [OK]"
    fi
    
    echo ""
    
    # Print overall health status
    if [ "$HEALTH_STATUS" = "HEALTHY" ]; then
        echo -e "${GREEN}Overall Status:      $HEALTH_STATUS${NC}"
    else
        echo -e "${RED}Overall Status:      $HEALTH_STATUS${NC}"
    fi
    
    echo -e "${BLUE}================================${NC}"
    echo ""
}

################################################################################
# Function: Print health explanation
################################################################################
print_health_explanation() {
    local cpu=$1
    local memory=$2
    local disk=$3
    
    echo ""
    echo -e "${YELLOW}================================${NC}"
    echo -e "${YELLOW}   HEALTH STATUS EXPLANATION${NC}"
    echo -e "${YELLOW}================================${NC}"
    echo ""
    
    echo -e "${ORANGE}Issues Identified:${NC}"
    if [ ${#HEALTH_ISSUES[@]} -gt 0 ]; then
        for i in "${!HEALTH_ISSUES[@]}"; do
            echo "  $((i + 1)). ${HEALTH_ISSUES[$i]}"
        done
    else
        echo "  No issues found"
    fi
    
    echo ""
    echo -e "${ORANGE}Recommendations:${NC}"
    if [ ${#HEALTH_RECOMMENDATIONS[@]} -gt 0 ]; then
        for i in "${!HEALTH_RECOMMENDATIONS[@]}"; do
            echo "  $((i + 1)). ${HEALTH_RECOMMENDATIONS[$i]}"
        done
    else
        echo "  No immediate recommendations"
    fi
    
    echo ""
    
    # Detailed analysis
    if [ "$HEALTH_STATUS" = "HEALTHY" ]; then
        echo -e "${GREEN}Analysis:${NC}"
        echo "  The virtual machine is operating within acceptable parameters."
        echo "  All monitored resources (CPU, Memory, Disk) are below the ${THRESHOLD}% threshold."
        echo "  No immediate action is required, but continued monitoring is recommended."
    else
        echo -e "${RED}Analysis:${NC}"
        
        if (( $(echo "$cpu >= $THRESHOLD" | bc -l) )); then
            echo "  - HIGH CPU USAGE (${cpu}%): System is experiencing high processor load."
            echo "    This may indicate CPU-bound tasks or inefficient processes."
        fi
        
        if (( $(echo "$memory >= $THRESHOLD" | bc -l) )); then
            used_mem=$(get_used_memory_gb)
            total_mem=$(get_total_memory_gb)
            echo "  - HIGH MEMORY USAGE (${memory}%): System is using ${used_mem}GB of ${total_mem}GB RAM."
            echo "    Memory pressure may impact system performance."
        fi
        
        if (( $(echo "$disk >= $THRESHOLD" | bc -l) )); then
            used_disk=$(get_used_disk_gb)
            total_disk=$(get_total_disk_gb)
            echo "  - HIGH DISK USAGE (${disk}%): System has used ${used_disk}GB of ${total_disk}GB disk space."
            echo "    Low disk space can affect system stability and performance."
        fi
    fi
    
    echo ""
    echo -e "${YELLOW}================================${NC}"
    echo ""
}

################################################################################
# Function: Print verbose report
################################################################################
print_verbose_report() {
    local cpu=$1
    local memory=$2
    local disk=$3
    
    echo -e "${YELLOW}Verbose System Information:${NC}"
    echo ""
    
    # Detailed CPU info
    echo -e "${YELLOW}CPU Details:${NC}"
    if command -v nproc &> /dev/null; then
        local cores=$(nproc)
        echo "  Number of CPU Cores: $cores"
    fi
    echo "  Current CPU Usage: $cpu%"
    echo "  Load Average: $(cat /proc/loadavg | awk '{print $1, $2, $3}')"
    echo ""
    
    # Detailed Memory info
    echo -e "${YELLOW}Memory Details:${NC}"
    free -h | grep -E "Mem" 
    used_mem=$(get_used_memory_gb)
    total_mem=$(get_total_memory_gb)
    echo "  Used / Total: ${used_mem}GB / ${total_mem}GB"
    echo "  Utilization: $memory%"
    echo ""
    
    # Detailed Disk info
    echo -e "${YELLOW}Disk Details:${NC}"
    df -h / | tail -2 | head -1
    used_disk=$(get_used_disk_gb)
    total_disk=$(get_total_disk_gb)
    echo "  Used / Total: ${used_disk}GB / ${total_disk}GB"
    echo "  Root Partition Utilization: $disk%"
    echo ""
    
    # System information
    echo -e "${YELLOW}System Information:${NC}"
    echo "  Hostname: $(hostname)"
    echo "  Kernel: $(uname -r)"
    echo "  OS: $(lsb_release -d 2>/dev/null | cut -f2)"
    echo "  Uptime: $(uptime -p 2>/dev/null || uptime)"
    echo ""
}

################################################################################
# Main Script Execution
################################################################################
main() {
    # Parse command line arguments
    parse_arguments "$@"
    
    echo -e "${YELLOW}Analyzing VM Health...${NC}"
    echo ""
    
    # Get metrics
    local cpu=$(get_cpu_utilization)
    local memory=$(get_memory_utilization)
    local disk=$(get_disk_utilization)
    
    # Determine health status and build explanation
    determine_health_status "$cpu" "$memory" "$disk"
    
    # Print reports
    print_health_report "$cpu" "$memory" "$disk"
    
    # Print explanation if requested
    if [ "$EXPLAIN" = true ]; then
        print_health_explanation "$cpu" "$memory" "$disk"
    fi
    
    # Print verbose report if requested
    if [ "$VERBOSE" = true ]; then
        print_verbose_report "$cpu" "$memory" "$disk"
    fi
    
    # Exit with appropriate status code
    if [ "$HEALTH_STATUS" = "HEALTHY" ]; then
        exit 0
    else
        exit 1
    fi
}

# Run main function
main "$@"
