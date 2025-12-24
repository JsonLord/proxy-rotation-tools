#!/bin/bash
# Proxy Rotator Script
# Automatically fetches, tests, and rotates free HTTPS proxies for curl requests
# Usage examples:
#   source proxy_rotator.sh
#   curl_with_proxy "https://httpbin.org/ip"
#   curl_with_proxy "https://httpbin.org/headers" "-H "User-Agent: Custom""

# Function to fetch HTTPS proxies from free-proxy-list.net
fetch_proxies() {
    echo "Fetching HTTPS proxies from https://free-proxy-list.net/..."
    # Use curl to get the webpage and extract proxy addresses with HTTPS support
    curl -s https://free-proxy-list.net/ |     grep -oP '\d+\.\d+\.\d+\.\d+:\d+' |     head -n 20  # Limit to first 20 proxies for speed
}

# Function to test a proxy for connectivity and functionality
# Returns 0 if proxy works, 1 otherwise
test_proxy() {
    local proxy=$1
    echo "Testing proxy $proxy..."
    # Use curl to test the proxy with a timeout of 10 seconds
    if curl -s --proxy "https://$proxy" --max-time 10 "https://httpbin.org/ip" >/dev/null 2>&1; then
        return 0
    else
        return 1
    fi
}

# Function to rotate through working proxies for curl requests
# Usage: curl_with_proxy <url> [curl_options]
curl_with_proxy() {
    local url=$1
    shift
    local curl_options="$@"
    local max_retries=3
    local retry_count=0
    local working_proxies=()

    # Fetch and test proxies
    echo "Fetching and testing proxies..."
    while IFS= read -r proxy; do
        if test_proxy "$proxy"; then
            echo "Proxy $proxy is working."
            working_proxies+=("$proxy")
        else
            echo "Proxy $proxy is not working."
        fi
    done < <(fetch_proxies)

    # If no working proxies found, exit with error
    if [ ${#working_proxies[@]} -eq 0 ]; then
        echo "No working proxies found. Exiting."
        return 1
    fi

    # Rotate through working proxies for the curl request
    for proxy in "${working_proxies[@]}"; do
        echo "Using proxy $proxy for request..."
        if curl --proxy "https://$proxy" $curl_options "$url"; then
            echo "Request successful with proxy $proxy."
            return 0
        else
            echo "Request failed with proxy $proxy."
            retry_count=$((retry_count + 1))
            if [ $retry_count -ge $max_retries ]; then
                echo "Max retries reached. Exiting."
                return 1
            fi
        fi
    done

    # If all proxies fail, exit with error
    echo "All proxies failed. Exiting."
    return 1
}

# Export functions so they can be used after sourcing
export -f fetch_proxies test_proxy curl_with_proxy
