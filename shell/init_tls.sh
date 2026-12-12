#!/usr/bin/env bash
installType='yum -y install'
upgrade="yum -y update"
echoType='echo -e'
# 打印
echoColor(){
    case $1 in
        # 红色
        "red")
            ${echoType} "\033[31m$2 \033[0m"
        ;;
        # 天蓝色
        "skyBlue")
            ${echoType} "\033[36m$2 \033[0m"
        ;;
        # 绿色
        "green")
            ${echoType} "\033[32m$2 \033[0m"
        ;;
        # 白色
        "white")
            ${echoType} "\033[37m$2 \033[0m"
        ;;
        "magenta")
            ${echoType} "\033[31m$2 \033[0m"
        ;;
        # 黄色
        "yellow")
            ${echoType} "\033[33m$2 \033[0m"
        ;;
    esac
}
# 选择系统执行工具
checkSystem(){

	if [[ -f /etc/redhat-release ]] || grep -qiE "centos|red hat|redhat" /proc/version
	then
		release="centos"
		installType='yum -y install'
		upgrade="yum update -y"
	elif grep -qi "debian" /etc/issue /proc/version
    then
		release="debian"
		installType='apt -y install'
		upgrade="apt update -y"
	elif grep -qi "ubuntu" /etc/issue /proc/version
	then
		release="ubuntu"
		installType='apt -y install'
		upgrade="apt update -y"
    fi
    if [[ -z ${release} ]]
    then
        echoColor red "本脚本不支持此系统，请将下方日志反馈给开发者"
        cat /etc/issue
        cat /proc/version
        exit 0;
    fi
}
# 安装Caddy
installCaddy(){
    if [[ "${release}" == "debian" || "${release}" == "ubuntu" ]]; then
        sudo apt install -y debian-keyring debian-archive-keyring apt-transport-https curl gnupg2 >/dev/null 2>&1
        curl -1sLf 'https://dl.cloudsmith.io/public/caddy/stable/gpg.key' | sudo gpg --dearmor --yes -o /usr/share/keyrings/caddy-stable-archive-keyring.gpg >/dev/null 2>&1
        curl -1sLf 'https://dl.cloudsmith.io/public/caddy/stable/debian.deb.txt' | sudo tee /etc/apt/sources.list.d/caddy-stable.list >/dev/null 2>&1
        chmod o+r /usr/share/keyrings/caddy-stable-archive-keyring.gpg /etc/apt/sources.list.d/caddy-stable.list >/dev/null 2>&1
        sudo apt update >/dev/null 2>&1
        ${installType} caddy >/dev/null 2>&1
    elif [[ "${release}" == "centos" ]]; then
        if command -v dnf >/dev/null 2>&1; then
            dnf install -y 'dnf-command(copr)' >/dev/null 2>&1
            dnf copr enable -y @caddy/caddy >/dev/null 2>&1
            dnf install -y caddy >/dev/null 2>&1
        else
            ${installType} yum-plugin-copr >/dev/null 2>&1
            yum copr enable -y @caddy/caddy >/dev/null 2>&1
            ${installType} caddy >/dev/null 2>&1
        fi
    fi
    if ! command -v caddy >/dev/null 2>&1; then
        local caddyArch="amd64"
        if [[ "$(uname -m)" == "aarch64" || "$(uname -m)" == "arm64" ]]; then
            caddyArch="arm64"
        fi
        curl -fsSL "https://caddyserver.com/api/download?os=linux&arch=${caddyArch}" -o /usr/bin/caddy >/dev/null 2>&1 && chmod +x /usr/bin/caddy
    fi
    if [[ ! -f /lib/systemd/system/caddy.service && ! -f /usr/lib/systemd/system/caddy.service && ! -f /etc/systemd/system/caddy.service ]]; then
        cat <<'EOF' >/etc/systemd/system/caddy.service
[Unit]
Description=Caddy
Documentation=https://caddyserver.com/docs/
After=network.target network-online.target
Requires=network-online.target

[Service]
Type=notify
User=root
Group=root
ExecStart=/usr/bin/caddy run --environ --config /etc/caddy/Caddyfile
ExecReload=/usr/bin/caddy reload --config /etc/caddy/Caddyfile --force
TimeoutStopSec=5s
LimitNOFILE=1048576
AmbientCapabilities=CAP_NET_ADMIN CAP_NET_BIND_SERVICE

[Install]
WantedBy=multi-user.target
EOF
        systemctl daemon-reload >/dev/null 2>&1
    fi
}
# 安装工具包
installTools(){
    echoColor yellow "更新"
    ${upgrade}
    if ! command -v socat >/dev/null 2>&1
    then
        echoColor yellow "\nsocat未安装，安装中\n"
        ${installType} socat >/dev/null
        echoColor green "socat安装完毕"
    fi
    echoColor yellow "\n检测是否安装Caddy"
    if ! command -v caddy >/dev/null 2>&1
    then
        echoColor yellow "caddy未安装，安装中\n"
        installCaddy
        echoColor green "caddy安装完毕"
    else
        echoColor green "caddy已安装\n"
    fi
    echoColor yellow "检测是否安装acme.sh"
    if [[ ! -f ~/.acme.sh/acme.sh ]]
    then
        echoColor yellow "\nacme.sh未安装，安装中\n"
        curl -s https://get.acme.sh | sh >/dev/null
        echoColor green "acme.sh安装完毕\n"
    else
        echoColor green "acme.sh已安装\n"
    fi

}
# 恢复配置
resetCaddyConfig(){
    if [[ -f /tmp/v2ray-agent/caddy/Caddyfile.bak ]]; then
        if ! cp -f /tmp/v2ray-agent/caddy/Caddyfile.bak /etc/caddy/Caddyfile; then
            echoColor red "Caddy配置恢复失败，请检查备份文件\n"
            return 1
        fi
    else
        rm -f /etc/caddy/Caddyfile || return 1
    fi
    echoColor green "\n恢复配置完毕"
}
# 备份
bakConfig(){
    mkdir -p /tmp/v2ray-agent/caddy /etc/caddy || return 1
    rm -f /tmp/v2ray-agent/caddy/Caddyfile.bak
    if [[ -f /etc/caddy/Caddyfile ]]; then
        cp -f /etc/caddy/Caddyfile /tmp/v2ray-agent/caddy/Caddyfile.bak || return 1
    fi
}
# 检查Caddy服务是否运行
isCaddyRunning(){
    systemctl is-active --quiet caddy
}
startCaddy(){
    systemctl start caddy || return 1
    isCaddyRunning
}
stopCaddy(){
    if ! isCaddyRunning; then
        return 0
    fi
    systemctl stop caddy || return 1
    ! isCaddyRunning
}
restoreCaddyState(){
    local restoreResult=0
    if ! stopCaddy; then
        echoColor red "临时Caddy服务停止失败，请检查服务状态\n"
        restoreResult=1
    fi
    resetCaddyConfig || return 1
    if [[ ${restoreResult} != 0 ]]; then
        return 1
    fi
    if [[ ${caddyStatus} = 2 ]] && ! startCaddy; then
        echoColor red "Caddy恢复启动失败，请检查服务状态\n"
        return 1
    fi
    return 0
}

# 安装证书
installTLS(){
    while true; do
        echoColor yellow "请输入域名【例:blog.v2ray-agent.com】："
        read -r domain || return 1
        if [[ -n ${domain} ]]; then
            break
        fi
        echoColor red "域名未填写\n"
    done
    # 备份
    if ! bakConfig; then
        echoColor red "Caddy配置备份失败，退出证书申请\n"
        return 1
    fi

    cat <<EOF >/etc/caddy/Caddyfile
{
	auto_https off
	admin off
}

http://${domain}:80 {
	handle /test {
		respond "5NX2O9XQKP" 200
	}
}
EOF
    local caddyStatus=1
    if isCaddyRunning
    then
        caddyStatus=2;
        if ! stopCaddy; then
            echoColor red "Caddy停止失败，无法申请证书\n"
            restoreCaddyState
            return 1
        fi
        sleep 0.5
    fi
    if ! startCaddy; then
        echoColor red "Caddy启动失败，无法验证域名\n"
        restoreCaddyState
        return 1
    fi
    echoColor yellow "\n验证域名以及服务器是否可用"
    if curl -s "http://${domain}/test" | grep -q 5NX2O9XQKP
    then
        if ! stopCaddy; then
            echoColor red "Caddy停止失败，无法继续申请证书\n"
            restoreCaddyState
            return 1
        fi
        sleep 0.5
        echoColor green "服务可用，生成TLS中，请等待\n"
    else
        echoColor red "服务不可用请检测dns配置是否正确"
        # 恢复备份
        restoreCaddyState
        return 1
    fi
    if ! sudo ~/.acme.sh/acme.sh --issue -d "${domain}" --standalone -k ec-384 >/dev/null; then
        echoColor red "证书申请失败，请检查acme日志\n"
        restoreCaddyState
        return 1
    fi
    if ! ~/.acme.sh/acme.sh --installcert -d "${domain}" --fullchainpath "/tmp/v2ray-agent/caddy/${domain}.crt" --keypath "/tmp/v2ray-agent/caddy/${domain}.key" --ecc >/dev/null; then
        echoColor red "证书安装失败，请检查acme日志\n"
        restoreCaddyState
        return 1
    fi
    if [[ ! -s /tmp/v2ray-agent/caddy/${domain}.key ]]
    then
        echoColor red "证书key生成失败，请重新运行"
        restoreCaddyState
        return 1
    elif [[ ! -s /tmp/v2ray-agent/caddy/${domain}.crt ]]
    then
        echoColor red "证书crt生成失败，请重新运行"
        restoreCaddyState
        return 1
    fi
    echoColor green "证书生成成功"
    echoColor green "证书目录/tmp/v2ray-agent/caddy"
    ls /tmp/v2ray-agent/caddy

    restoreCaddyState
}

init(){
    echoColor red "\n=============================="
    echoColor yellow "此脚本注意事项"
    echoColor green "   1.会安装依赖所需依赖"
    echoColor green "   2.会把Caddy配置文件备份"
    echoColor green "   3.会安装Caddy、acme.sh，如果已安装则使用已经存在的"
    echoColor green "   4.安装完毕或者安装失败会自动恢复备份，请不要手动关闭脚本"
    echoColor green "   5.执行期间请不要重启机器"
    echoColor green "   6.备份文件和证书文件都在/tmp下面，请注意留存"
    echoColor green "   7.如果多次执行则将上次生成备份和生成的证书强制覆盖"
    echoColor green "   8.证书默认ec-384"
    echoColor green "   9.下个版本会加入通配符证书生成[todo]"
    echoColor green "   10.可以生成多个不同域名的证书[包含子域名]，具体速率请查看[https://letsencrypt.org/zh-cn/docs/rate-limits/]"
    echoColor green "   11.兼容Centos、Ubuntu、Debian"
    echoColor green "   12.Github[https://github.com/tobby888/v2ray-agent]"
    echoColor red "=============================="
    echoColor yellow "请输入[y]执行脚本，[任意]结束:"
    read -r isExecStatus
    if [[ ${isExecStatus} = "y" ]]
    then
        installTools
        installTLS
    else
        echoColor green "欢迎下次使用"
        exit
    fi
}
checkSystem
init
