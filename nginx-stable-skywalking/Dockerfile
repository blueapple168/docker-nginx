# syntax=docker/dockerfile:1
# =====================================================================
# UOS + nginx (stable) + SkyWalking nginx-lua 追踪 多架构镜像
# linux/amd64 + linux/arm64, 由 TARGETARCH/$TARGETPLATFORM 区分架构
#
# 方案 (阿里云 OpenTelemetry 接入文档 + skywalking-nginx-lua 官方示例):
#   - skywalking-nginx-lua 为纯 Lua 埋点库, 依赖 OpenResty 生态:
#     LuaJIT2 + lua-nginx-module (add-module 编译进 nginx) + lua-cjson
#   - lua-nginx-module 自 0.10.16 起强制依赖 lua-resty-core (+ lua-resty-lrucache),
#     缺失时 nginx 启动即报 "failed to load the 'resty.core' module"
#     注意: resty-core 对 lua-nginx-module 严格版本配对 (base.lua 检查 ngx_lua_version):
#     v0.1.31 <-> 0.10.28, v0.1.32 <-> 0.10.29 (与 v0.10.29R2 配套)
#     版本不配对时报 "ngx_http_lua_module 0.10.28 required"
#   - skywalking-nginx-lua v1.0.1 已自带 resty/http.lua、resty/jit-uuid.lua,
#     无需另装 lua-resty-http / lua-resty-jit-uuid
#   - 接线遵循官方 examples/nginx.conf:
#     init_worker_by_lua: serviceName/instance -> startBackendTimer(OAP 地址)
#     rewrite_by_lua: tracer:start("upstream service")
#     body_filter_by_lua: tracer:finish()
#     log_by_lua: tracer:prepareForReport()
#
# 构建参数 (build-args 可覆盖):
#   NGINX_VERSION               nginx 源码版本 (workflow 传入, 与 stable 系列对齐)
#   LUAJIT_VERSION              openresty/luajit2 tag
#   LUA_NGINX_MODULE_VERSION    openresty/lua-nginx-module tag (R2 系列兼容新 nginx)
#   LUA_RESTY_CORE_VERSION      lua-resty-core tag
#   LUA_RESTY_LRUCACHE_VERSION  lua-resty-lrucache tag
#   LUA_TABLEPOOL_VERSION       lua-tablepool tag (skywalking util.lua 主 chunk
#                               无条件 require; 自身依赖 table.new/table.clear,
#                               由 openresty luajit2 fork 内置提供)
#   LUA_CJSON_VERSION           lua-cjson tag
#   SKYWALKING_NGINX_LUA_VERSION apache/skywalking-nginx-lua tag
# =====================================================================
ARG NGINX_VERSION=1.30.8
ARG LUAJIT_VERSION=v2.1-20250826
ARG LUA_NGINX_MODULE_VERSION=v0.10.29R2
ARG LUA_RESTY_CORE_VERSION=v0.1.32
ARG LUA_RESTY_LRUCACHE_VERSION=v0.13
ARG LUA_TABLEPOOL_VERSION=v0.03
ARG LUA_CJSON_VERSION=2.1.0.11
ARG SKYWALKING_NGINX_LUA_VERSION=v1.0.1

# 基础镜像: ghcr.io/blueapple168/uos-server-20-1070a (UOS Server 20, RHEL 8 兼容, glibc 2.28)
ARG OS_VERSION=20-1070a
FROM --platform=$TARGETPLATFORM ghcr.io/blueapple168/uos-server-20-1070a:latest
ARG OS_VERSION

LABEL org.opencontainers.image.authors="blueapple" \
      org.opencontainers.image.version="1.0" \
      org.opencontainers.image.description="nginx-stable with SkyWalking nginx-lua tracing (source build)" \
      os="UOS Linux" \
      os.version="${OS_VERSION}" \
      component="base-image"

# BuildKit 内置目标架构变量：arm64 => aarch64；amd64 => x86_64
ARG TARGETARCH

ARG NGINX_VERSION
ARG LUAJIT_VERSION
ARG LUA_NGINX_MODULE_VERSION
ARG LUA_RESTY_CORE_VERSION
ARG LUA_RESTY_LRUCACHE_VERSION
ARG LUA_TABLEPOOL_VERSION
ARG LUA_CJSON_VERSION
ARG SKYWALKING_NGINX_LUA_VERSION

ENV NGINX_VERSION=${NGINX_VERSION} \
    LUAJIT_PREFIX=/usr/local/luajit \
    TZ=Asia/Shanghai \
    LANG=C.UTF-8 \
    LC_ALL=C.UTF-8

RUN set -eux; \
    # ---------- UOS 源修复 + 编译依赖 ----------
    # UOS 企业源 URL 中 $StateMode 变量容器内未定义导致 401, 替换为有效状态值 (同 check-fair)
    sed -i 's/\$StateMode/ufu/g' /etc/yum.repos.d/*.repo; \
    yum makecache; \
    yum install -y --setopt=install_weak_deps=false --nodocs \
        gcc gcc-c++ make curl tar gzip \
        pcre-devel openssl-devel zlib-devel; \
    \
    # ---------- 下载源码 ----------
    mkdir -p /usr/src; \
    cd /usr/src; \
    curl -fsSL --retry 3 "https://nginx.org/download/nginx-${NGINX_VERSION}.tar.gz" -o nginx.tar.gz; \
    curl -fsSL --retry 3 "https://codeload.github.com/openresty/luajit2/tar.gz/refs/tags/${LUAJIT_VERSION}" -o luajit2.tar.gz; \
    curl -fsSL --retry 3 "https://codeload.github.com/openresty/lua-nginx-module/tar.gz/refs/tags/${LUA_NGINX_MODULE_VERSION}" -o lua-nginx-module.tar.gz; \
    curl -fsSL --retry 3 "https://codeload.github.com/openresty/lua-resty-core/tar.gz/refs/tags/${LUA_RESTY_CORE_VERSION}" -o lua-resty-core.tar.gz; \
    curl -fsSL --retry 3 "https://codeload.github.com/openresty/lua-resty-lrucache/tar.gz/refs/tags/${LUA_RESTY_LRUCACHE_VERSION}" -o lua-resty-lrucache.tar.gz; \
    curl -fsSL --retry 3 "https://codeload.github.com/openresty/lua-tablepool/tar.gz/refs/tags/${LUA_TABLEPOOL_VERSION}" -o lua-tablepool.tar.gz; \
    curl -fsSL --retry 3 "https://codeload.github.com/openresty/lua-cjson/tar.gz/refs/tags/${LUA_CJSON_VERSION}" -o lua-cjson.tar.gz; \
    curl -fsSL --retry 3 "https://codeload.github.com/apache/skywalking-nginx-lua/tar.gz/refs/tags/${SKYWALKING_NGINX_LUA_VERSION}" -o skywalking-nginx-lua.tar.gz; \
    tar zxf nginx.tar.gz; \
    tar zxf luajit2.tar.gz; \
    tar zxf lua-nginx-module.tar.gz; \
    tar zxf lua-resty-core.tar.gz; \
    tar zxf lua-resty-lrucache.tar.gz; \
    tar zxf lua-tablepool.tar.gz; \
    tar zxf lua-cjson.tar.gz; \
    tar zxf skywalking-nginx-lua.tar.gz; \
    # 目录名统一去掉 tag 前缀 v
    LUAJIT_DIR="luajit2-${LUAJIT_VERSION#v}"; \
    LUA_MOD_DIR="lua-nginx-module-${LUA_NGINX_MODULE_VERSION#v}"; \
    CORE_DIR="lua-resty-core-${LUA_RESTY_CORE_VERSION#v}"; \
    LRUCACHE_DIR="lua-resty-lrucache-${LUA_RESTY_LRUCACHE_VERSION#v}"; \
    TABLEPOOL_DIR="lua-tablepool-${LUA_TABLEPOOL_VERSION#v}"; \
    CJSON_DIR="lua-cjson-${LUA_CJSON_VERSION#v}"; \
    SW_DIR="skywalking-nginx-lua-${SKYWALKING_NGINX_LUA_VERSION#v}"; \
    \
    # ---------- LuaJIT2 ----------
    cd "${LUAJIT_DIR}"; \
    make PREFIX=/usr/local/luajit; \
    make install PREFIX=/usr/local/luajit; \
    ln -sf /usr/local/luajit/lib/libluajit-5.1.so.2 /usr/lib64/libluajit-5.1.so.2; \
    cd /usr/src; \
    \
    # ---------- lua-cjson (skywalking 唯一缺省的外部依赖) ----------
    cd "${CJSON_DIR}"; \
    make LUA_INCLUDE_DIR=/usr/local/luajit/include/luajit-2.1; \
    make install LUA_CPATH=/usr/local/lib/lua/5.1; \
    cd /usr/src; \
    \
    # ---------- 归集 lua 库 (resty-core / lrucache / skywalking) ----------
    LUA_LIB_DIR=/usr/local/nginx/lua; \
    mkdir -p "${LUA_LIB_DIR}"; \
    cp -r "${SW_DIR}/lib/"* "${LUA_LIB_DIR}/"; \
    cp -r "${CORE_DIR}/lib/"* "${LUA_LIB_DIR}/"; \
    cp -r "${LRUCACHE_DIR}/lib/"* "${LUA_LIB_DIR}/"; \
    cp "${TABLEPOOL_DIR}/lib/"*.lua "${LUA_LIB_DIR}/"; \
    \
    # ---------- 认证补丁 ----------
    # skywalking-nginx-lua v1.0.1 的上报请求只带 Content-Type, 不支持认证;
    # 而 OAP 开启 receiver-sharing-server authentication 后会拒绝无令牌的上报。
    # OAP HTTP 上报的认证头与 Java/NodeJS agent 的 gRPC token 对应 (同值)。
    # 补丁: client.lua 的三个上报请求 (reportProperties/keepAlive/v3/segments)
    # 统一追加认证头; 令牌由环境变量 SW_AUTHENTICATION 注入,
    # 头名称可用 SW_AUTHENTICATION_HEADER 覆盖 (默认 Authentication)。
    sed -i '/^local Const = require/a local AUTH_TOKEN = os.getenv("SW_AUTHENTICATION") or ""' \
        "${LUA_LIB_DIR}/skywalking/client.lua"; \
    sed -i '/^local Const = require/a local AUTH_HEADER = os.getenv("SW_AUTHENTICATION_HEADER") or "Authentication"' \
        "${LUA_LIB_DIR}/skywalking/client.lua"; \
    sed -i 's|            \["Content-Type"\] = "application/json",|            ["Content-Type"] = "application/json",\n            [AUTH_HEADER] = AUTH_TOKEN,|' \
        "${LUA_LIB_DIR}/skywalking/client.lua"; \
    # 校验补丁结果: 2 处变量定义 + 3 处请求头 = 5 行
    grep -cE "AUTH_TOKEN|AUTH_HEADER" "${LUA_LIB_DIR}/skywalking/client.lua" | grep -qx "5"; \
    \
    # ---------- HTTPS 支持补丁 ----------
    # OAP 网关走 TLS (如 https://<OAP地址>:<HTTPS端口>), bundled lua-resty-http v0.14
    # 对 https 默认 ssl_verify=true, 自签/内部 CA 证书必然握手失败。
    # 给三个上报请求统一追加 ssl_verify = false (内网自签场景标准做法)。
    sed -i 's|        method = "POST",|        method = "POST",\n        ssl_verify = false,|' \
        "${LUA_LIB_DIR}/skywalking/client.lua"; \
    grep -c "ssl_verify = false" "${LUA_LIB_DIR}/skywalking/client.lua" | grep -qx "3"; \
    \
    # ---------- nginx 编译 (lua-nginx-module 编入) ----------
    CC_OPT_COMMON="-O2 -g -pipe -Wall -Werror=format-security -Wp,-D_FORTIFY_SOURCE=2 -Wp,-D_GLIBCXX_ASSERTIONS -fexceptions -fstack-protector-strong -grecord-gcc-switches -fasynchronous-unwind-tables -fstack-clash-protection -fPIC"; \
    cd "nginx-${NGINX_VERSION}"; \
    LUAJIT_LIB=/usr/local/luajit/lib LUAJIT_INC=/usr/local/luajit/include/luajit-2.1 \
    ./configure \
        --prefix=/etc/nginx \
        --sbin-path=/usr/sbin/nginx \
        --modules-path=/usr/lib64/nginx/modules \
        --conf-path=/etc/nginx/nginx.conf \
        --error-log-path=/var/log/nginx/error.log \
        --http-log-path=/var/log/nginx/access.log \
        --pid-path=/var/run/nginx.pid \
        --lock-path=/var/run/nginx.lock \
        --http-client-body-temp-path=/var/cache/nginx/client_temp \
        --http-proxy-temp-path=/var/cache/nginx/proxy_temp \
        --http-fastcgi-temp-path=/var/cache/nginx/fastcgi_temp \
        --http-uwsgi-temp-path=/var/cache/nginx/uwsgi_temp \
        --http-scgi-temp-path=/var/cache/nginx/scgi_temp \
        --user=nginx --group=nginx \
        --with-compat \
        --with-file-aio \
        --with-threads \
        --with-http_addition_module \
        --with-http_auth_request_module \
        --with-http_dav_module \
        --with-http_flv_module \
        --with-http_gunzip_module \
        --with-http_gzip_static_module \
        --with-http_mp4_module \
        --with-http_random_index_module \
        --with-http_realip_module \
        --with-http_secure_link_module \
        --with-http_slice_module \
        --with-http_ssl_module \
        --with-http_stub_status_module \
        --with-http_sub_module \
        --with-http_v2_module \
        --with-mail \
        --with-mail_ssl_module \
        --with-stream \
        --with-stream_realip_module \
        --with-stream_ssl_module \
        --with-stream_ssl_preread_module \
        --with-cc-opt="${CC_OPT_COMMON}" \
        --with-ld-opt='-Wl,-rpath,/usr/local/luajit/lib -Wl,-z,relro -Wl,-z,now -pie' \
        --add-module="/usr/src/${LUA_MOD_DIR}"; \
    make -j"$(nproc)"; \
    make install; \
    \
    # ---------- 运行环境准备 ----------
    if ! getent group nginx >/dev/null; then groupadd -r nginx; fi; \
    if ! getent passwd nginx >/dev/null; then \
        useradd -r -g nginx -s /sbin/nologin -d /var/cache/nginx nginx; \
    fi; \
    mkdir -p /var/cache/nginx/client_temp /var/run/nginx /usr/share/nginx/html; \
    # prefix=/etc/nginx 时 make install 会把 html 放到 /etc/nginx/html, 迁移到标准位置
    if [ -d /etc/nginx/html ]; then \
        cp -r /etc/nginx/html/50x.html /usr/share/nginx/html/ 2>/dev/null || true; \
        rm -rf /etc/nginx/html; \
        ln -s /usr/share/nginx/html /etc/nginx/html; \
    fi; \
    ln -sf /dev/stdout /var/log/nginx/access.log; \
    ln -sf /dev/stderr /var/log/nginx/error.log; \
    /usr/sbin/nginx -V 2>&1 | grep -q "lua-nginx-module" || { echo "lua-nginx-module 未编入" >&2; exit 1; }; \
    \
    # ---------- 清理 ----------
    rm -rf /usr/src/nginx* /usr/src/luajit2* /usr/src/lua-nginx-module* \
           /usr/src/lua-resty-core* /usr/src/lua-resty-lrucache* \
           /usr/src/lua-tablepool* \
           /usr/src/lua-cjson* /usr/src/skywalking-nginx-lua* /usr/src/*.tar.gz \
           /var/cache/yum/* /var/tmp/* /tmp/*; \
    yum clean all; \
    yum -y remove gcc gcc-c++ make pcre-devel openssl-devel zlib-devel; \
    yum autoremove -y --setopt=install_weak_deps=false || true; \
    rm -rf /var/log/*.log /usr/share/man/* /usr/share/doc/*

COPY nginx.conf /etc/nginx/nginx.conf
COPY default.conf /etc/nginx/conf.d/default.conf
COPY start.sh /usr/local/bin/start.sh
COPY index.html /usr/share/nginx/html/index.html

# 构建期配置校验: nginx -t 会加载 resty.core, 能提前发现 lua-nginx-module 与
# lua-resty-core 版本不配对问题 (否则只能在容器启动时暴露)
RUN /usr/sbin/nginx -t

RUN chmod +x /usr/local/bin/start.sh; \
    chown -R nginx:nginx /var/cache/nginx; \
    chmod -R 755 /var/cache/nginx; \
    ln -sf "/usr/share/zoneinfo/${TZ}" /etc/localtime; \
    echo "${TZ}" > /etc/timezone

# SkyWalking 运行时配置 (全部走环境变量, 无需改配置文件)
ENV SW_SERVICE_NAME=default::nginx-service \
    SW_SERVICE_INSTANCE=nginx-instance-1 \
    SW_COLLECTOR_ADDRESS= \
    SW_AUTHENTICATION= \
    SW_AUTHENTICATION_HEADER=Authentication \
    SW_IGNORE_SUFFIX=.jpg,.jpeg,.js,.css,.png,.bmp,.gif,.ico,.mp3,.mp4,.svg

EXPOSE 8080

ENTRYPOINT ["/usr/local/bin/start.sh"]
