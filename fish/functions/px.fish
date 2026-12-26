function px --description "Toggle Clash proxy on/off"
    if set -q HTTP_PROXY; or set -q HTTPS_PROXY; or set -q ALL_PROXY
        unproxy
    else
        proxy
    end
end
