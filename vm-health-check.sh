#!/bin/bash

# Function to check CPU usage
check_cpu() {
    cpu_usage=$(mpstat | awk 'NR==4{print 100 - $13}')
    if (( $(echo "$cpu_usage < 60" | bc -l) )); then
        echo "CPU usage: $cpu_usage% - Healthy"
        return 0
    else
        echo "CPU usage: $cpu_usage% - Unhealthy"
        return 1
    fi
}

# Function to check memory usage
check_memory() {
    memory_usage=$(free | awk 'FNR==2{printf("%.2f", $3*100/$2)}')
    if (( $(echo "$memory_usage < 60" | bc -l) )); then
        echo "Memory usage: $memory_usage% - Healthy"
        return 0
    else
        echo "Memory usage: $memory_usage% - Unhealthy"
        return 1
    fi
}

# Function to check disk space usage
check_disk() {
    disk_usage=$(df / | grep / | awk '{ print $5 }' | sed 's/%//g')
    if (( disk_usage < 60 )); then
        echo "Disk space usage: $disk_usage% - Healthy"
        return 0
    else
        echo "Disk space usage: $disk_usage% - Unhealthy"
        return 1
    fi
}

# Main function to check overall health
check_health() {
    echo "=========================================="
    echo "Virtual Machine Health Check"
    echo "=========================================="
    echo ""
    
    check_cpu
    cpu_status=$?
    echo ""
    
    check_memory
    memory_status=$?
    echo ""
    
    check_disk
    disk_status=$?
    echo ""
    
    # Determine overall health status
    if [[ $cpu_status -eq 0 && $memory_status -eq 0 && $disk_status -eq 0 ]]; then
        echo "=========================================="
        echo "Overall Health Status: HEALTHY"
        echo "=========================================="
    else
        echo "=========================================="
        echo "Overall Health Status: UNHEALTHY"
        echo "=========================================="
    fi
}

# Function to explain health status
explain_health() {
    echo "=========================================="
    echo "VM Health Check - Explanation"
    echo "=========================================="
    echo ""
    echo "This script monitors the health of your Ubuntu virtual machine based on three key metrics:"
    echo ""
    echo "1. CPU Usage:"
    echo "   - Healthy: Less than 60% utilized"
    echo "   - Unhealthy: 60% or more utilized"
    echo ""
    echo "2. Memory Usage:"
    echo "   - Healthy: Less than 60% utilized"
    echo "   - Unhealthy: 60% or more utilized"
    echo ""
    echo "3. Disk Space Usage:"
    echo "   - Healthy: Less than 60% utilized"
    echo "   - Unhealthy: 60% or more utilized"
    echo ""
    echo "Overall Status: HEALTHY only if all three metrics are below 60% threshold"
    echo "Overall Status: UNHEALTHY if any metric is at or above 60% threshold"
    echo ""
    echo "=========================================="
    echo "Current Health Status:"
    echo "=========================================="
    check_health
}

# Main script logic
if [[ "$1" == "--explain" ]]; then
    explain_health
else
    check_health
fi
