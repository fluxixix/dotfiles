function px --description "Toggle Clash proxy on/off"
    if set -q HTTP_PROXY; or set -q http_proxy; or set -q HTTPS_PROXY; or set -q https_proxy; or set -q ALL_PROXY; or set -q all_proxy
        unproxy
    else
        proxy
    end
end
