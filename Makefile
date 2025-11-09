# GameFi2048 Makefile
# 簡化常用的 Foundry 命令

.PHONY: help install build test coverage clean deploy verify format lint

# 默認目標：顯示幫助
help:
	@echo "GameFi2048 - Foundry 項目管理"
	@echo ""
	@echo "可用命令："
	@echo "  make install    - 安裝依賴"
	@echo "  make build      - 編譯合約"
	@echo "  make test       - 運行測試"
	@echo "  make test-v     - 運行測試（詳細模式）"
	@echo "  make test-vv    - 運行測試（更詳細）"
	@echo "  make coverage   - 生成測試覆蓋率報告"
	@echo "  make clean      - 清理編譯產物"
	@echo "  make deploy-local   - 本地部署（測試）"
	@echo "  make deploy-sepolia - 部署到 Sepolia 測試網"
	@echo "  make format     - 格式化代碼"
	@echo "  make lint       - 運行 Slither 靜態分析"
	@echo "  make snapshot   - 生成 Gas 快照"

# 安裝依賴
install:
	@echo "安裝 Foundry 依賴..."
	forge install foundry-rs/forge-std --no-commit
	forge install OpenZeppelin/openzeppelin-contracts-upgradeable --no-commit
	forge install OpenZeppelin/openzeppelin-contracts --no-commit
	@echo "依賴安裝完成！"

# 更新依賴
update:
	@echo "更新依賴..."
	forge update

# 編譯合約
build:
	@echo "編譯合約..."
	forge build

# 運行測試（標準模式）
test:
	@echo "運行測試..."
	forge test

# 運行測試（詳細模式 -v）
test-v:
	@echo "運行測試（詳細模式）..."
	forge test -v

# 運行測試（更詳細模式 -vv）
test-vv:
	@echo "運行測試（更詳細模式）..."
	forge test -vv

# 運行測試（最詳細模式 -vvvv）
test-vvvv:
	@echo "運行測試（最詳細模式）..."
	forge test -vvvv

# 運行特定測試
test-contract:
	@echo "運行特定合約的測試..."
	@read -p "輸入測試合約名稱（如 GameVaultTest）: " contract; \
	forge test --match-contract $$contract -vv

test-function:
	@echo "運行特定測試函數..."
	@read -p "輸入測試函數名稱（如 testDeposit）: " func; \
	forge test --match-test $$func -vvvv

# 測試覆蓋率
coverage:
	@echo "生成測試覆蓋率報告..."
	forge coverage

# 生成詳細的覆蓋率報告（lcov 格式）
coverage-report:
	@echo "生成 lcov 覆蓋率報告..."
	forge coverage --report lcov
	@echo "覆蓋率報告已生成到 lcov.info"

# Gas 快照
snapshot:
	@echo "生成 Gas 快照..."
	forge snapshot

# 清理編譯產物
clean:
	@echo "清理編譯產物..."
	forge clean
	rm -rf cache_forge out

# 格式化代碼
format:
	@echo "格式化 Solidity 代碼..."
	forge fmt

# 檢查代碼格式
format-check:
	@echo "檢查代碼格式..."
	forge fmt --check

# 本地部署（Fork 測試）
deploy-local:
	@echo "在本地測試部署..."
	forge script script/Deploy.s.sol --fork-url http://localhost:8545

# 本地 Anvil 節點
anvil:
	@echo "啟動本地 Anvil 節點..."
	anvil

# 部署到 Sepolia 測試網
deploy-sepolia:
	@echo "部署到 Sepolia 測試網..."
	forge script script/Deploy.s.sol:DeployScript \
		--rpc-url $(SEPOLIA_RPC_URL) \
		--broadcast \
		--verify \
		-vvvv

# 部署到 Goerli 測試網
deploy-goerli:
	@echo "部署到 Goerli 測試網..."
	forge script script/Deploy.s.sol:DeployScript \
		--rpc-url $(GOERLI_RPC_URL) \
		--broadcast \
		--verify \
		-vvvv

# 部署到主網（需要二次確認）
deploy-mainnet:
	@echo "⚠️  警告：即將部署到主網！"
	@read -p "確定要繼續嗎？(yes/no): " confirm; \
	if [ "$$confirm" = "yes" ]; then \
		forge script script/Deploy.s.sol:DeployScript \
			--rpc-url $(MAINNET_RPC_URL) \
			--broadcast \
			--verify \
			-vvvv; \
	else \
		echo "部署已取消"; \
	fi

# 驗證合約
verify:
	@echo "驗證合約..."
	@read -p "輸入合約地址: " addr; \
	@read -p "輸入合約路徑（如 contracts/GameToken.sol:GameToken）: " path; \
	@read -p "輸入鏈 ID（如 11155111 for Sepolia）: " chain; \
	forge verify-contract $$addr $$path --chain-id $$chain --watch

# 運行 Slither 靜態分析
lint:
	@echo "運行 Slither 靜態分析..."
	@if command -v slither >/dev/null 2>&1; then \
		slither .; \
	else \
		echo "❌ Slither 未安裝"; \
		echo "安裝命令：pip3 install slither-analyzer"; \
	fi

# 運行 Mythril 安全分析
mythril:
	@echo "運行 Mythril 安全分析..."
	@if command -v myth >/dev/null 2>&1; then \
		myth analyze contracts/GameVault.sol; \
	else \
		echo "❌ Mythril 未安裝"; \
		echo "安裝命令：pip3 install mythril"; \
	fi

# 查看合約大小
size:
	@echo "檢查合約大小..."
	forge build --sizes

# 生成文檔
docs:
	@echo "生成合約文檔..."
	forge doc

# 啟動文檔服務器
docs-serve:
	@echo "啟動文檔服務器..."
	forge doc --serve

# 檢查環境
check-env:
	@echo "檢查環境配置..."
	@if [ -f .env ]; then \
		echo "✅ .env 文件存在"; \
	else \
		echo "❌ .env 文件不存在"; \
		echo "請從 .env.example 複製：cp .env.example .env"; \
	fi
	@if [ -n "$(PRIVATE_KEY)" ]; then \
		echo "✅ PRIVATE_KEY 已設置"; \
	else \
		echo "❌ PRIVATE_KEY 未設置"; \
	fi

# 初始化項目（首次使用）
init: install
	@echo "初始化項目..."
	@if [ ! -f .env ]; then \
		cp .env.example .env; \
		echo "✅ 已創建 .env 文件，請編輯並填入配置"; \
	fi
	@echo "初始化完成！"
	@echo "下一步："
	@echo "  1. 編輯 .env 文件，填入私鑰和 RPC URLs"
	@echo "  2. 運行 'make build' 編譯合約"
	@echo "  3. 運行 'make test' 測試合約"

# 完整測試流程（編譯 + 測試 + 覆蓋率）
test-all: build test coverage
	@echo "✅ 完整測試流程完成！"

# 部署前檢查
pre-deploy: format-check test
	@echo "部署前檢查..."
	@echo "✅ 代碼格式正確"
	@echo "✅ 測試通過"
	@echo "準備部署！"

