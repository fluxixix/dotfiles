function unproxy --description "Disable Clash proxy"
    set -e HTTP_PROXY
    set -e http_proxy
    set -e HTTPS_PROXY
    set -e https_proxy
    set -e ALL_PROXY
    set -e all_proxy
    set -e NO_PROXY
    set -e no_proxy
    echo -e "\033[0;31m[✗] Proxy disabled\033[0m"
end
