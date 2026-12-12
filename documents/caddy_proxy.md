# 1. 打开 Caddy 配置文件

```bash
vim /etc/caddy/conf.d/alone.caddy
```

# 2. 添加反向代理配置

- 如需配置 HTTP/1.1 回落反向代理，找到 `http://:31300` 站点块中的 `handle @validHost`
- 如需配置 HTTP/2 (h2c) 回落反向代理，找到 `http://<你的域名>:31302` 站点块中的默认 `handle`

> 下方以配置 HTTP/1.1 反向代理作为示例（HTTP/2 同理写入 `31302` 站点块即可）

```caddyfile
# 如果要添加到根路由，则替换 handle @validHost 中的静态文件指令为 reverse_proxy
handle @validHost {
	header Strict-Transport-Security "max-age=15552000; preload"
	reverse_proxy 127.0.0.1:3003
}

# 如果只需要添加额外的子路径，则额外写一个 handle 块，路径可自定义
handle /test* {
	reverse_proxy 127.0.0.1:3003
}

# 完整配置示例（HTTP/2 写入 31302 端口对应的站点块即可）
http://:31300 {
	bind 127.0.0.1
	@validHost host example.com
	handle @validHost {
		handle /s/* {
			header Content-Type "text/plain; charset=utf-8"
			uri strip_prefix /s
			root * /etc/v2ray-agent/subscribe
			file_server
		}
		handle /test* {
			reverse_proxy 127.0.0.1:3003
		}
		handle {
			header Strict-Transport-Security "max-age=15552000; preload"
			reverse_proxy 127.0.0.1:3003
		}
	}
	handle {
		respond 403
	}
}
```

# 3. 校验并重启 Caddy

```bash
caddy validate --config /etc/caddy/Caddyfile
systemctl restart caddy
```
