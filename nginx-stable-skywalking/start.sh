#!/bin/bash
# nginx + SkyWalking 启动脚本: 时区设置 -> 配置校验 -> 前台运行
set -euo pipefail

# ---------- 时区 ----------
export TZ="${TZ:-Asia/Shanghai}"
if [ -f "/usr/share/zoneinfo/${TZ}" ]; then
    ln -sf "/usr/share/zoneinfo/${TZ}" /etc/localtime
    echo "${TZ}" > /etc/timezone
fi

# ---------- 启动信息 ----------
echo "==========================================="
echo " nginx + SkyWalking nginx-lua"
echo "==========================================="
echo "Service:    ${SW_SERVICE_NAME:-default::nginx-service}"
echo "Instance:   ${SW_SERVICE_INSTANCE:-nginx-instance-1}"
if [ -n "${SW_COLLECTOR_ADDRESS:-}" ]; then
    echo "Collector:  ${SW_COLLECTOR_ADDRESS}"
else
    echo "Collector:  <未设置, 上报关闭, 仅本地埋点>"
fi
if [ -n "${SW_AUTHENTICATION:-}" ]; then
    echo "Auth:       已配置 (${SW_AUTHENTICATION_HEADER:-Authentication} 头)"
else
    echo "Auth:       <未配置>"
fi
echo "Timezone:   ${TZ}"
echo "==========================================="

# ---------- 配置校验 ----------
if ! nginx -t; then
    echo "ERROR: nginx 配置校验失败" >&2
    exit 1
fi

# ---------- 信号处理 + 前台运行 ----------
trap 'echo "Shutting down nginx..."; nginx -s quit' TERM INT

exec nginx -g "daemon off;"
