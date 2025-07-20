#!/bin/bash
# Enhanced Log File Analyzer - Compatible Version

# Check arguments
if [ $# -ne 1 ]; then
    echo "Usage: $0 <log_file>"
    exit 1
fi

log_file="$1"

# Validate file
if [ ! -f "$log_file" ]; then
    echo "Error: File $log_file does not exist"
    exit 1
fi

# Function to generate exact count bar graph
generate_bar() {
    local count=$1
    printf -v bar "%${count}s" ""
    echo "${bar// /█} ($count)"
}

# Count message types
error_count=$(grep -c -i "ERROR" "$log_file")
warning_count=$(grep -c -i "WARNING" "$log_file")
info_count=$(grep -c -i "INFO" "$log_file")

# Get top 5 error messages (full message)
top_errors=$(grep -i "ERROR" "$log_file" | sed -E 's/^.*ERROR: //' | sort | uniq -c | sort -nr | head -5)

# Get first and last errors
first_error=$(grep -i -m 1 "ERROR" "$log_file")
last_error=$(grep -i "ERROR" "$log_file" | tail -1)

# Calculate hourly frequency with precise boundaries
declare -A hour_counts=(
    ["00-04"]=0 ["04-08"]=0 ["08-12"]=0 
    ["12-16"]=0 ["16-20"]=0 ["20-24"]=0
)

while read -r line; do
    # Extract timestamp using awk for compatibility
    timestamp=$(echo "$line" | awk 'match($0, /\[[0-9]{4}-[0-9]{2}-[0-9]{2} [0-9]{2}:[0-9]{2}:[0-9]{2}\]/) {print substr($0, RSTART+1, RLENGTH-2)}')
    
    if [ -n "$timestamp" ]; then
        hour=$(echo "$timestamp" | awk -F'[: ]' '{print $2}')
        minute=$(echo "$timestamp" | awk -F: '{print $2}')
        
        # Convert to minutes since midnight for precise comparison
        total_minutes=$((10#$hour * 60 + 10#$minute))
        
        # Categorize with precise boundaries
        if [ $total_minutes -ge 0 -a $total_minutes -lt 240 ]; then ((hour_counts["00-04"]++))
        elif [ $total_minutes -ge 240 -a $total_minutes -lt 480 ]; then ((hour_counts["04-08"]++))
        elif [ $total_minutes -ge 480 -a $total_minutes -lt 720 ]; then ((hour_counts["08-12"]++))
        elif [ $total_minutes -ge 720 -a $total_minutes -lt 960 ]; then ((hour_counts["12-16"]++))
        elif [ $total_minutes -ge 960 -a $total_minutes -lt 1200 ]; then ((hour_counts["16-20"]++))
        else ((hour_counts["20-24"]++))
        fi
    fi
done < <(grep -i "ERROR" "$log_file")

# Generate report
timestamp=$(date +"%Y%m%d_%H%M%S")
report_file="log_analysis_${timestamp}.txt"

{
    echo "===== LOG FILE ANALYSIS REPORT ====="
    echo "File: $log_file"
    echo "Analyzed on: $(date '+%a, %b %d, %Y %I:%M:%S %p')"
    echo "Size: $(du -h "$log_file" | cut -f1) ($(wc -c < "$log_file" | awk '{printf "%'"'"'d", $1}') bytes)"

    echo -e "\nMESSAGE COUNTS:"
    echo "ERROR: $(printf "%'d" "$error_count") messages"
    echo "WARNING: $(printf "%'d" "$warning_count") messages"
    echo "INFO: $(printf "%'d" "$info_count") messages"

    echo -e "\nTOP 5 ERROR MESSAGES:"
    echo "$top_errors" | awk '{printf "%6d %s\n", $1, $2}'

    echo -e "\nERROR TIMELINE:"
    echo "First error: $first_error"
    echo "Last error:  $last_error"

    echo -e "\nError frequency by hour:"
    echo "Note: Time ranges include from first minute to last minute (e.g., 00-04 means 00:00-03:59)"
    for hour in 00-04 04-08 08-12 12-16 16-20 20-24; do
        printf "%5s: %s\n" "$hour" "$(generate_bar ${hour_counts[$hour]})"
    done

    echo -e "\nError distribution:"
    echo "Total errors: $error_count"
    for hour in 00-04 04-08 08-12 12-16 16-20 20-24; do
        if [ $error_count -gt 0 ]; then
            percentage=$(( ${hour_counts[$hour]} * 100 / error_count ))
        else
            percentage=0
        fi
        printf "%5s: %3d%%\n" "$hour" "$percentage"
    done

} | tee "$report_file"

echo "Report saved to: $report_file"