# 基础镜像由 compose 传入；COPY --from 不能使用变量，故将 Node 单独做成命名 stage
ARG PYTHON_IMAGE=python:3.12-slim
ARG NODE_IMAGE=node:20-slim
FROM ${NODE_IMAGE} AS node_vendor
FROM ${PYTHON_IMAGE}
ARG APT_USE_TSINGHUA=0
ARG UV_LOCK_REWRITE_TO_OFFICIAL_PYPI=1
COPY --from=ghcr.io/astral-sh/uv:0.7.2 /uv /uvx /bin/
COPY --from=node_vendor /usr/local/bin /usr/local/bin
COPY --from=node_vendor /usr/local/lib/node_modules /usr/local/lib/node_modules
COPY --from=node_vendor /usr/local/include /usr/local/include
COPY --from=node_vendor /usr/local/share /usr/local/share

# 设置工作目录
WORKDIR /app

# 环境变量设置
ENV TZ=Asia/Shanghai \
    UV_PROJECT_ENVIRONMENT="/usr/local" \
    UV_COMPILE_BYTECODE=1 \
    DEBIAN_FRONTEND=noninteractive

RUN npm install -g npm@latest && npm cache clean --force

# 时区、可选清华 apt、系统依赖（默认官方 Debian；代理 fake-ip 下勿强制清华）
RUN set -ex \
    && ln -snf /usr/share/zoneinfo/$TZ /etc/localtime && echo $TZ > /etc/timezone \
    && if [ "$APT_USE_TSINGHUA" = "1" ]; then \
         sed -i 's|deb.debian.org|mirrors.tuna.tsinghua.edu.cn|g' /etc/apt/sources.list.d/debian.sources \
         && sed -i 's|security.debian.org/debian-security|mirrors.tuna.tsinghua.edu.cn/debian-security|g' /etc/apt/sources.list.d/debian.sources; \
       fi \
    && apt-get update \
    && apt-get install -y --no-install-recommends --fix-missing \
        curl \
        ffmpeg \
        libpq5 \
        libsm6 \
        libxext6 \
    && apt-get clean \
    && rm -rf /var/lib/apt/lists/*


# 复制项目配置文件
COPY ../backend/pyproject.toml /app/pyproject.toml
COPY ../backend/.python-version /app/.python-version
COPY ../backend/uv.lock /app/uv.lock

# uv.lock 含清华制品 URL；pyproject 里 [[tool.uv.index]] default 也是清华。构建 sdist（如 forbiddenfruit）时 uv 会从 default index 拉 setuptools，必须一并改写。
RUN if [ "$UV_LOCK_REWRITE_TO_OFFICIAL_PYPI" = "1" ]; then \
      sed -i \
        's|https://pypi.tuna.tsinghua.edu.cn/simple|https://pypi.org/simple|g; s|https://pypi.tuna.tsinghua.edu.cn/packages/|https://files.pythonhosted.org/packages/|g' \
        /app/uv.lock \
      && sed -i 's|https://pypi.tuna.tsinghua.edu.cn/simple|https://pypi.org/simple|g' /app/pyproject.toml; \
    fi

RUN --mount=type=cache,target=/root/.cache/uv \
    uv sync --no-dev --frozen

# 激活虚拟环境并添加到PATH
ENV PATH="/app/.venv/bin:$PATH"
ENV PYTHONPATH="/app/package:$PYTHONPATH"

# 复制代码到容器中
COPY ../backend/package/yuxi /app/package/yuxi
COPY ../backend/server /app/server
