# GameFi2048 快速開始指南

## 📦 30 秒快速開始

```bash
# 1. 安裝 Foundry
curl -L https://foundry.paradigm.xyz | bash
foundryup

# 2. 克隆項目
git clone <your-repo-url>
cd GameFi2048

# 3. 安裝依賴
make install

# 4. 編譯
make build

# 5. 運行測試
make test

# 完成！✅
```

---

## 🎯 常用命令

### 開發命令

```bash
# 編譯合約
make build

# 運行測試
make test              # 標準模式
make test-vv           # 詳細模式
make test-vvvv         # 超詳細模式

# 測試覆蓋率
make coverage

# 格式化代碼
make format

# 清理編譯產物
make clean
```

### 部署命令

```bash
# 本地測試部署
make anvil             # 終端 1: 啟動本地節點
make deploy-local      # 終端 2: 部署

# 測試網部署
make deploy-sepolia    # Sepolia 測試網
make deploy-goerli     # Goerli 測試網

# 主網部署（需要確認）
make deploy-mainnet
```

### 其他命令

```bash
# Gas 報告
make snapshot

# 合約大小
make size

# 生成文檔
make docs
make docs-serve        # 啟動文檔服務器

# 查看所有命令
make help
```

---

## 🏗️ 第一次使用的完整流程

### 步驟 1: 環境準備

```bash
# 確認 Foundry 已安裝
forge --version

# 如果未安裝，執行：
curl -L https://foundry.paradigm.xyz | bash
foundryup
```

### 步驟 2: 初始化項目

```bash
# 克隆項目
git clone <your-repo-url>
cd GameFi2048

# 初始化（安裝依賴 + 創建 .env）
make init

# 編輯 .env 文件，填入配置
vim .env
```

### 步驟 3: 編譯和測試

```bash
# 編譯合約
make build

# 運行測試
make test-vv

# 查看覆蓋率
make coverage
```

### 步驟 4: 本地測試部署

```bash
# 終端 1: 啟動 Anvil 本地節點
make anvil

# 終端 2: 部署合約
make deploy-local
```

### 步驟 5: 測試網部署

```bash
# 確保 .env 配置正確
# 需要設置：
# - PRIVATE_KEY
# - SEPOLIA_RPC_URL
# - ETHERSCAN_API_KEY

# 部署到 Sepolia
make deploy-sepolia

# 查看部署地址
cat deployments/11155111.txt
```

---

## 📝 配置 .env 文件

```bash
# 複製範例文件
cp env.example .env

# 編輯 .env
vim .env
```

最小配置：

```env
# 私鑰（不帶 0x 前綴）
PRIVATE_KEY=your_private_key_here

# Sepolia RPC（從 Alchemy 或 Infura 獲取）
SEPOLIA_RPC_URL=https://eth-sepolia.alchemyapi.io/v2/YOUR-API-KEY

# Etherscan API Key（用於合約驗證）
ETHERSCAN_API_KEY=your_etherscan_api_key

# 管理員地址（可選，默認使用部署者地址）
ADMIN_ADDRESS=0x...

# 遊戲參數（可選，有默認值）
MIN_BET_AMOUNT=1000000000000000000      # 1 ETH
MAX_BET_AMOUNT=100000000000000000000    # 100 ETH
```

---

## 🧪 運行特定測試

### 測試特定合約

```bash
# GameToken 測試
forge test --match-contract GameTokenTest -vv

# GameVault 測試
forge test --match-contract GameVaultTest -vv

# GameLogic 測試
forge test --match-contract GameLogicTest -vv
```

### 測試特定函數

```bash
# 測試存款功能
forge test --match-test testDeposit -vvvv

# 測試提款功能
forge test --match-test testWithdraw -vvvv

# 測試遊戲功能
forge test --match-test testPlayGame -vvvv
```

### 查看 Gas 使用

```bash
# Gas 報告
forge test --gas-report

# 特定測試的 Gas
forge test --match-test testDeposit --gas-report
```

---

## 🔍 合約交互示例

### 使用 cast 命令行工具

```bash
# 查詢合約信息
cast call <TOKEN_ADDRESS> "name()(string)" --rpc-url $SEPOLIA_RPC_URL
cast call <TOKEN_ADDRESS> "symbol()(string)" --rpc-url $SEPOLIA_RPC_URL
cast call <TOKEN_ADDRESS> "totalSupply()(uint256)" --rpc-url $SEPOLIA_RPC_URL

# 查詢玩家餘額
cast call <VAULT_ADDRESS> "balanceOf(address)(uint256)" <PLAYER_ADDRESS> --rpc-url $SEPOLIA_RPC_URL

# 發送交易（需要私鑰）
cast send <TOKEN_ADDRESS> "approve(address,uint256)" <VAULT_ADDRESS> 1000000000000000000 \
  --private-key $PRIVATE_KEY \
  --rpc-url $SEPOLIA_RPC_URL
```

### 使用 Foundry Script

創建 `script/Interact.s.sol`:

```solidity
pragma solidity ^0.8.20;

import "forge-std/Script.sol";
import "../contracts/GameToken.sol";
import "../contracts/GameVault.sol";
import "../contracts/GameLogic.sol";

contract InteractScript is Script {
    function run() public {
        vm.startBroadcast();
        
        GameToken token = GameToken(0x...);
        GameVault vault = GameVault(0x...);
        GameLogic logic = GameLogic(0x...);
        
        // 批准 Vault
        token.approve(address(vault), 100 ether);
        
        // 存款
        vault.deposit(100 ether);
        
        // 玩遊戲
        logic.playGame(10 ether);
        
        vm.stopBroadcast();
    }
}
```

運行：

```bash
forge script script/Interact.s.sol --rpc-url $SEPOLIA_RPC_URL --broadcast
```

---

## 🐛 常見問題

### 問題 1: `forge: command not found`

**解決方案**:

```bash
# 安裝 Foundry
curl -L https://foundry.paradigm.xyz | bash
source ~/.bashrc  # 或 source ~/.zshrc
foundryup
```

### 問題 2: 依賴安裝失敗

**解決方案**:

```bash
# 清理並重新安裝
rm -rf lib/
make install
```

### 問題 3: 編譯錯誤

**解決方案**:

```bash
# 清理並重新編譯
make clean
make build
```

### 問題 4: 測試失敗

**解決方案**:

```bash
# 查看詳細日誌
forge test -vvvv

# 運行特定失敗的測試
forge test --match-test <test_name> -vvvv
```

### 問題 5: 部署時 Gas 不足

**解決方案**:

```bash
# 確保錢包有足夠的測試幣
# Sepolia 水龍頭：https://sepoliafaucet.com/

# 檢查餘額
cast balance <YOUR_ADDRESS> --rpc-url $SEPOLIA_RPC_URL
```

### 問題 6: 合約驗證失敗

**解決方案**:

```bash
# 手動驗證
forge verify-contract <CONTRACT_ADDRESS> \
  contracts/GameToken.sol:GameToken \
  --chain-id 11155111 \
  --watch \
  --etherscan-api-key $ETHERSCAN_API_KEY
```

---

## 📚 下一步

- 閱讀 [README.md](README.md) 了解項目詳情
- 閱讀 [ARCHITECTURE.md](ARCHITECTURE.md) 了解架構設計
- 閱讀 [PROJECT_STRUCTURE.md](PROJECT_STRUCTURE.md) 了解項目結構
- 查看 [合約源碼](contracts/) 學習實現細節
- 查看 [測試代碼](test/) 學習測試方法

---

## 🆘 獲取幫助

- 查看 [Foundry 文檔](https://book.getfoundry.sh/)
- 查看 [OpenZeppelin 文檔](https://docs.openzeppelin.com/)
- 提交 [GitHub Issues](https://github.com/your-repo/issues)

---

**快速開始版本**: 1.0.0  
**最後更新**: 2024

