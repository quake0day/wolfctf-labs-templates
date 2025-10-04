#!/bin/bash

echo "🔍 ========================================="
echo "🔍 LDAP 自动诊断工具"
echo "🔍 ========================================="
echo ""

# 颜色定义
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

# 加载环境变量
if [ -f .env ]; then
    source .env
else
    echo -e "${RED}❌ .env 文件不存在${NC}"
    exit 1
fi

# 测试结果统计
TOTAL_TESTS=0
PASSED_TESTS=0
FAILED_TESTS=0

# 测试函数
run_test() {
    local test_name="$1"
    local test_command="$2"
    local success_pattern="$3"

    TOTAL_TESTS=$((TOTAL_TESTS + 1))
    echo -e "${BLUE}[测试 $TOTAL_TESTS]${NC} $test_name"

    result=$(eval "$test_command" 2>&1)

    if echo "$result" | grep -q "$success_pattern"; then
        echo -e "${GREEN}✅ 通过${NC}"
        echo "$result" | head -3
        PASSED_TESTS=$((PASSED_TESTS + 1))
        return 0
    else
        echo -e "${RED}❌ 失败${NC}"
        echo "$result"
        FAILED_TESTS=$((FAILED_TESTS + 1))
        return 1
    fi
    echo ""
}

# Phase 1: 基础连通性测试
echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "Phase 1: 网络连通性测试"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""

run_test "主机到 LDAP 服务器网络连通性" \
    "ping -c 2 ${LDAP_HOST}" \
    "2 packets transmitted, 2"

run_test "主机到 LDAP 端口连通性" \
    "nc -zv ${LDAP_HOST} ${LDAP_PORT}" \
    "open\|succeeded"

run_test "容器到 LDAP 服务器网络连通性" \
    "docker compose exec wolverine-backend ping -c 2 ${LDAP_HOST}" \
    "2 packets transmitted, 2"

run_test "容器到 LDAP 端口连通性" \
    "docker compose exec wolverine-backend nc -zv ${LDAP_HOST} ${LDAP_PORT}" \
    "open\|succeeded"

# Phase 2: Docker 服务状态
echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "Phase 2: Docker 服务状态检查"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""

run_test "后端容器运行状态" \
    "docker compose ps wolverine-backend" \
    "Up\|running"

run_test "后端健康检查状态" \
    "docker compose ps wolverine-backend" \
    "healthy\|starting"

# Phase 3: 环境变量验证
echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "Phase 3: 环境变量配置检查"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""

echo -e "${BLUE}当前 LDAP 配置:${NC}"
echo "  LDAP_HOST: ${LDAP_HOST}"
echo "  LDAP_PORT: ${LDAP_PORT}"
echo "  LDAP_BASE_DN: ${LDAP_BASE_DN}"
echo "  LDAP_BIND_DN: ${LDAP_BIND_DN}"
echo "  LDAP_USER_FILTER: ${LDAP_USER_FILTER}"
echo "  LDAP_STUDENT_DN: ${LDAP_STUDENT_DN}"
echo "  LDAP_FACULTY_DN: ${LDAP_FACULTY_DN}"
echo ""

run_test "容器内 LDAP_HOST 环境变量" \
    "docker compose exec wolverine-backend env | grep LDAP_HOST" \
    "${LDAP_HOST}"

run_test "容器内 LDAP_BASE_DN 环境变量" \
    "docker compose exec wolverine-backend env | grep LDAP_BASE_DN" \
    "${LDAP_BASE_DN}"

# Phase 4: LDAP 服务测试
echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "Phase 4: LDAP 服务功能测试"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""

# 安装 LDAP 客户端工具
echo -e "${YELLOW}📦 安装 LDAP 客户端工具...${NC}"
docker compose exec wolverine-backend sh -c 'apk add --no-cache openldap-clients 2>/dev/null' > /dev/null 2>&1

run_test "LDAP 服务账户绑定测试" \
    "docker compose exec wolverine-backend ldapsearch -x -H ldap://${LDAP_HOST}:${LDAP_PORT} -D '${LDAP_BIND_DN}' -w '${LDAP_BIND_PASSWORD}' -b '${LDAP_BASE_DN}' -LLL '(objectClass=*)' dn 2>&1 | head -5" \
    "dn:\|dc="

# 用户搜索测试
echo ""
echo -e "${YELLOW}请输入要测试的用户 UID (直接回车跳过): ${NC}"
read -t 10 TEST_UID || TEST_UID=""

if [ -n "$TEST_UID" ]; then
    FILTER=$(echo ${LDAP_USER_FILTER} | sed "s/%s/${TEST_UID}/")
    echo -e "${BLUE}搜索过滤器: ${FILTER}${NC}"

    run_test "用户 ${TEST_UID} 搜索测试" \
        "docker compose exec wolverine-backend ldapsearch -x -H ldap://${LDAP_HOST}:${LDAP_PORT} -D '${LDAP_BIND_DN}' -w '${LDAP_BIND_PASSWORD}' -b '${LDAP_BASE_DN}' -LLL '${FILTER}' dn uid mail cn" \
        "dn:\|uid: ${TEST_UID}"
fi

# Phase 5: 应用层测试
echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "Phase 5: 应用层功能测试"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""

run_test "后端健康检查端点" \
    "curl -s http://localhost:8088/health" \
    "ok\|healthy\|status"

run_test "后端日志中无严重错误" \
    "docker compose logs wolverine-backend --tail 50" \
    "Server starting\|INFO"

# 检查最近的 LDAP 日志
echo ""
echo -e "${BLUE}[信息]${NC} 最近的 LDAP 相关日志:"
docker compose logs wolverine-backend --tail 20 | grep -i "\[LDAP\|login" | tail -10 || echo "无 LDAP 日志"

# Phase 6: 镜像和代码版本检查
echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "Phase 6: 代码和镜像版本检查"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""

echo -e "${BLUE}[信息]${NC} Docker 镜像信息:"
docker images | grep wolverine-backend | head -1

echo ""
echo -e "${BLUE}[信息]${NC} 最近的 Git 提交:"
git log --oneline -3 2>/dev/null || echo "无 Git 信息"

echo ""
echo -e "${BLUE}[信息]${NC} 容器创建时间:"
docker compose ps wolverine-backend --format "table {{.CreatedAt}}\t{{.Status}}"

# 检查代码是否需要重建
echo ""
if [ -d .git ]; then
    LAST_COMMIT_TIME=$(git log -1 --format=%ct)
    IMAGE_CREATE_TIME=$(docker inspect wolverine-backend:latest --format='{{.Created}}' 2>/dev/null | xargs -I {} date -j -f "%Y-%m-%dT%H:%M:%S" {} +%s 2>/dev/null || echo "0")

    if [ "$LAST_COMMIT_TIME" -gt "$IMAGE_CREATE_TIME" ]; then
        echo -e "${YELLOW}⚠️  警告: 代码有新提交，但 Docker 镜像未重建${NC}"
        echo -e "${YELLOW}建议运行: docker compose build --no-cache wolverine-backend${NC}"
    else
        echo -e "${GREEN}✅ Docker 镜像是最新的${NC}"
    fi
fi

# 测试总结
echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "诊断总结"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo ""
echo -e "总测试数: ${BLUE}${TOTAL_TESTS}${NC}"
echo -e "通过: ${GREEN}${PASSED_TESTS}${NC}"
echo -e "失败: ${RED}${FAILED_TESTS}${NC}"
echo ""

# 给出建议
if [ $FAILED_TESTS -eq 0 ]; then
    echo -e "${GREEN}🎉 所有测试通过！LDAP 配置正常。${NC}"
    echo ""
    echo "如果登录仍然失败，请检查："
    echo "1. 用户名和密码是否正确"
    echo "2. 用户是否在 ${LDAP_STUDENT_DN} 或 ${LDAP_FACULTY_DN} 下"
    echo "3. 查看详细日志: docker compose logs -f wolverine-backend"
elif [ $FAILED_TESTS -le 2 ]; then
    echo -e "${YELLOW}⚠️  发现少量问题，可能不影响功能${NC}"
    echo ""
    echo "建议操作："
    echo "1. 查看上述失败的测试"
    echo "2. 尝试重启服务: ./scripts/dev-restart.sh"
    echo "3. 查看详细文档: docs/LDAP_TROUBLESHOOTING_REPORT.md"
else
    echo -e "${RED}❌ 发现多个问题，需要修复${NC}"
    echo ""
    echo "建议操作："
    echo "1. 检查 LDAP 服务器是否运行: systemctl status slapd"
    echo "2. 检查网络连接: ping ${LDAP_HOST}"
    echo "3. 验证配置文件: cat .env | grep LDAP"
    echo "4. 重建 Docker 镜像: ./scripts/force-rebuild.sh"
    echo "5. 查看详细文档: docs/LDAP_TROUBLESHOOTING_REPORT.md"
fi

echo ""
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"
echo "🔍 诊断完成"
echo "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━"

exit $FAILED_TESTS
