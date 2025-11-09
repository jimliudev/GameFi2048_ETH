# GameFi2048 - 區塊鏈遊戲平台 (Vault 模式)

一個基於 Solidity 的 GameFi 平台智能合約架構，採用「Vault 模式」（資金庫模式）設計，確保資金安全和遊戲公平性。

## 📋 目錄

- [項目簡介](#項目簡介)
- [核心特性](#核心特性)
- [架構設計](#架構設計)
- [合約說明](#合約說明)
- [安全特性](#安全特性)
- [快速開始](#快速開始)
- [部署指南](#部署指南)
- [測試](#測試)
- [許可證](#許可證)

## 🎮 項目簡介

GameFi2048 是一個採用 Vault 模式的區塊鏈遊戲平台。玩家必須先將遊戲代幣存入中央的 `GameVault` 合約，然後才能在遊戲中消費。這種設計模式提供了以下優勢：

- **資金安全**：玩家資金集中管理，減少合約交互次數
- **Gas 優化**：遊戲內交易只需更新內部狀態，無需頻繁的 ERC-20 轉賬
- **可擴展性**：新遊戲模組可輕鬆接入現有的 Vault 系統
- **審計友好**：資金流向清晰可追溯

## ✨ 核心特性

### 🔐 安全性

- ✅ 使用 OpenZeppelin 可升級合約標準
- ✅ UUPS 代理模式實現可升級性
- ✅ 細粒度的角色權限控制 (AccessControl)
- ✅ 重入攻擊防護 (ReentrancyGuard)
- ✅ 緊急暫停機制 (Pausable)
- ✅ 嚴格遵守 Checks-Effects-Interactions 模式
- ✅ SafeERC20 防止代幣轉賬失敗

### 🎯 功能完整

- ✅ 完整的 ERC-20 遊戲代幣實現
- ✅ 資金庫存取款系統
- ✅ 遊戲邏輯與資金分離
- ✅ 詳細的事件日誌記錄
- ✅ 遊戲統計數據追蹤

### 🚀 可升級性

- ✅ 所有核心合約支持 UUPS 升級
- ✅ 保留管理員升級權限
- ✅ 版本追蹤機制

## 🏗️ 架構設計

```
┌─────────────┐
│   玩家錢包   │
└──────┬──────┘
       │ deposit() / withdraw()
       ↓
┌─────────────────────────────┐
│      GameVault.sol          │
│   (中央資金庫合約)           │
│                             │
│  - balances mapping         │
│  - deposit()                │
│  - withdraw()               │
│  - spend()   ← 只能由遊戲調用│
│  - credit()  ← 只能由遊戲調用│
└──────────┬──────────────────┘
           │ GAME_LOGIC_ROLE
           ↓
┌─────────────────────────────┐
│     GameLogic.sol           │
│   (遊戲邏輯合約)             │
│                             │
│  - playGame()               │
│  - 調用 vault.spend()       │
│  - 調用 vault.credit()      │
└─────────────────────────────┘
```

## 📜 合約說明

### 1. GameToken.sol

基於 OpenZeppelin 的可升級 ERC-20 代幣合約。

**核心功能：**
- `mint()`: 鑄造新代幣（需要 MINTER_ROLE）
- `mintBatch()`: 批量鑄造（空投場景）
- 完整的 ERC-20 標準實現

**角色權限：**
- `MINTER_ROLE`: 鑄幣權限
- `UPGRADER_ROLE`: 合約升級權限
- `DEFAULT_ADMIN_ROLE`: 管理員權限

### 2. GameVault.sol

系統核心，作為玩家的資金庫。

**核心功能：**
- `deposit(uint256 _amount)`: 玩家存入代幣
- `withdraw(uint256 _amount)`: 玩家提取代幣
- `spend(address _user, uint256 _amount)`: 遊戲消費（僅限遊戲合約調用）
- `credit(address _user, uint256 _amount)`: 遊戲獎勵（僅限遊戲合約調用）
- `balanceOf(address _user)`: 查詢玩家內部餘額

**安全機制：**
- ReentrancyGuard 防止重入攻擊
- Pausable 緊急暫停功能
- Checks-Effects-Interactions 模式
- SafeERC20 安全代幣轉賬

**角色權限：**
- `GAME_LOGIC_ROLE`: 遊戲邏輯合約專用角色
- `PAUSER_ROLE`: 暫停權限
- `UPGRADER_ROLE`: 合約升級權限
- `DEFAULT_ADMIN_ROLE`: 管理員權限

### 3. GameLogic.sol

處理遊戲核心玩法的合約。

**核心功能：**
- `playGame(uint256 _betAmount)`: 玩家參與遊戲
- `playMultipleGames()`: 批量遊戲
- `setVaultAddress()`: 設置 Vault 地址
- `setBetLimits()`: 設置下注限額

**遊戲邏輯：**
- 玩家下注後，調用 `vault.spend()` 扣除賭注
- 執行遊戲邏輯（示例為 50% 獲勝機率）
- 獲勝時調用 `vault.credit()` 發放獎勵

⚠️ **重要提示**：示例使用偽隨機數，生產環境必須使用 Chainlink VRF 等可驗證隨機數來源。

**角色權限：**
- `GAME_OPERATOR_ROLE`: 遊戲操作權限
- `UPGRADER_ROLE`: 合約升級權限
- `DEFAULT_ADMIN_ROLE`: 管理員權限

## 🔒 安全特性

### 1. 權限控制

所有關鍵操作都受到嚴格的角色權限控制：

```solidity
// 只有擁有 GAME_LOGIC_ROLE 的合約才能調用
function spend(address _user, uint256 _amount) 
    external 
    onlyRole(GAME_LOGIC_ROLE) 
{ ... }
```

### 2. 重入攻擊防護

所有涉及外部調用的函數都使用 `nonReentrant` 修飾符：

```solidity
function withdraw(uint256 _amount) 
    external 
    whenNotPaused 
    nonReentrant 
{ ... }
```

### 3. Checks-Effects-Interactions 模式

嚴格遵守 CEI 模式，先檢查、後更新狀態、最後外部調用：

```solidity
function withdraw(uint256 _amount) external {
    // Checks: 檢查餘額
    require(balances[msg.sender] >= _amount, "Insufficient balance");
    
    // Effects: 更新狀態
    balances[msg.sender] -= _amount;
    
    // Interactions: 外部調用
    gameToken.safeTransfer(msg.sender, _amount);
}
```

### 4. 緊急暫停機制

管理員可以在緊急情況下暫停合約：

```solidity
function pause() external onlyRole(PAUSER_ROLE) {
    _pause();
}
```

### 5. 輸入驗證

所有函數都包含完整的輸入驗證：

```solidity
require(_amount > 0, "Amount must be greater than 0");
require(_user != address(0), "User is zero address");
require(balances[_user] >= _amount, "Insufficient balance");
```

## 🚀 快速開始

### 環境要求

- **Foundry**: 最新版本
- **Git**: 用於管理依賴
- **Make**: 簡化命令（可選）

### 安裝 Foundry

```bash
# 安裝 Foundry
curl -L https://foundry.paradigm.xyz | bash
foundryup
```

### 初始化項目

```bash
# 克隆項目
git clone <your-repo-url>
cd GameFi2048

# 安裝依賴
make install
# 或手動安裝
forge install foundry-rs/forge-std --no-commit
forge install OpenZeppelin/openzeppelin-contracts-upgradeable --no-commit
forge install OpenZeppelin/openzeppelin-contracts --no-commit

# 配置環境變數
cp .env.example .env
# 編輯 .env 填入配置
```

### 編譯合約

```bash
# 使用 Make
make build

# 或直接使用 Foundry
forge build
```

### 運行測試

```bash
# 基本測試
make test

# 詳細輸出
make test-vv

# 測試覆蓋率
make coverage

# 特定測試
forge test --match-contract GameVaultTest -vv
forge test --match-test testDeposit -vvvv
```

## 📦 部署指南

### 1. 配置環境變數

複製 `.env.example` 為 `.env` 並填入配置：

```bash
cp .env.example .env
```

編輯 `.env` 文件：

```env
PRIVATE_KEY=your_private_key_here
SEPOLIA_RPC_URL=https://eth-sepolia.alchemyapi.io/v2/YOUR-API-KEY
ETHERSCAN_API_KEY=your_etherscan_api_key
ADMIN_ADDRESS=0x...
MIN_BET_AMOUNT=1000000000000000000
MAX_BET_AMOUNT=100000000000000000000
```

### 2. 本地測試部署

使用 Anvil 本地節點測試部署流程：

```bash
# 終端 1: 啟動本地節點
make anvil

# 終端 2: 測試部署
make deploy-local
```

### 3. 部署到測試網

#### Sepolia 測試網

```bash
# 使用 Make
make deploy-sepolia

# 或直接使用 Foundry
forge script script/Deploy.s.sol:DeployScript \
  --rpc-url $SEPOLIA_RPC_URL \
  --broadcast \
  --verify \
  -vvvv
```

部署後，合約地址會自動保存到 `deployments/11155111.txt`。

#### Goerli 測試網

```bash
make deploy-goerli
```

### 4. 部署到主網

⚠️ **警告**: 部署到主網前請確保：
- 已完成完整的安全審計
- 在測試網上充分測試
- 使用多簽錢包管理管理員權限
- 設置合理的時間鎖

```bash
make deploy-mainnet
# 會要求二次確認
```

### 5. 手動驗證合約（如果自動驗證失敗）

```bash
# 使用 Make
make verify
# 然後按提示輸入地址、路徑和鏈 ID

# 或直接使用 Foundry
forge verify-contract <CONTRACT_ADDRESS> \
  contracts/GameToken.sol:GameToken \
  --chain-id 11155111 \
  --watch
```

## 🧪 測試

### 測試結構

所有測試使用 Foundry 的 `forge-std` 測試框架：

```
test/
├── GameToken.t.sol      # GameToken 單元測試 (15+ 測試)
├── GameVault.t.sol      # GameVault 單元測試 (25+ 測試)
└── GameLogic.t.sol      # GameLogic 單元測試 (20+ 測試)
```

### 運行測試

```bash
# 運行所有測試
make test

# 詳細輸出
make test-vv

# 最詳細輸出
make test-vvvv

# 運行特定測試文件
forge test --match-contract GameVaultTest -vv

# 運行特定測試函數
forge test --match-test testDeposit -vvvv

# 完整測試流程（編譯 + 測試 + 覆蓋率）
make test-all
```

### 測試覆蓋率

```bash
# 基本覆蓋率報告
make coverage

# 生成 lcov 格式報告
make coverage-report

# 使用 lcov 查看 HTML 報告
genhtml lcov.info -o coverage
open coverage/index.html
```

### Gas 報告

```bash
# 生成 Gas 快照
make snapshot

# 查看特定測試的 Gas 使用
forge test --gas-report
```

### 測試示例

```solidity
// test/GameVault.t.sol
function testDepositAndWithdraw() public {
    uint256 amount = 1000 ether;
    
    // 玩家存款
    vm.startPrank(player1);
    token.approve(address(vault), amount);
    vault.deposit(amount);
    
    assertEq(vault.balanceOf(player1), amount);
    
    // 玩家提款
    vault.withdraw(amount);
    assertEq(vault.balanceOf(player1), 0);
    vm.stopPrank();
}
```

## 📁 項目結構

```
GameFi2048/
├── contracts/              # 智能合約
│   ├── GameToken.sol      # ERC-20 遊戲代幣 (100 行)
│   ├── GameVault.sol      # 資金庫合約 (263 行)
│   ├── GameLogic.sol      # 遊戲邏輯合約 (338 行)
│   └── interfaces/        # 合約接口
│       └── IGameVault.sol
├── script/                # Foundry 部署腳本
│   └── Deploy.s.sol       # 主部署腳本
├── test/                  # Foundry 測試文件
│   ├── GameToken.t.sol    # GameToken 測試
│   ├── GameVault.t.sol    # GameVault 測試
│   └── GameLogic.t.sol    # GameLogic 測試
├── lib/                   # Foundry 依賴庫
│   ├── forge-std/
│   ├── openzeppelin-contracts-upgradeable/
│   └── openzeppelin-contracts/
├── foundry.toml           # Foundry 配置
├── remappings.txt         # Import 路徑映射
├── Makefile               # 常用命令快捷方式
├── .env.example           # 環境變數範例
├── .gitignore
├── README.md              # 項目說明
├── ARCHITECTURE.md        # 架構文檔
└── PROJECT_STRUCTURE.md   # 項目結構說明

詳細說明請參考 PROJECT_STRUCTURE.md
```

## 🔄 合約升級

使用 UUPS 模式升級合約：

```solidity
// 1. 編寫升級腳本 script/Upgrade.s.sol
contract UpgradeScript is Script {
    function run() public {
        vm.startBroadcast();
        
        // 部署新實現
        GameVaultV2 newImpl = new GameVaultV2();
        
        // 升級代理
        GameVault proxy = GameVault(PROXY_ADDRESS);
        proxy.upgradeTo(address(newImpl));
        
        vm.stopBroadcast();
    }
}
```

```bash
# 執行升級
forge script script/Upgrade.s.sol \
  --rpc-url $SEPOLIA_RPC_URL \
  --broadcast \
  --verify
```

## ⚠️ 注意事項

1. **隨機數安全**：示例使用偽隨機數，生產環境必須使用 Chainlink VRF
2. **資金池管理**：確保 GameVault 有足夠資金支付遊戲獎勵
3. **權限管理**：妥善保管管理員私鑰，建議使用多簽錢包
4. **審計**：部署前務必進行專業的安全審計
5. **測試網測試**：先在測試網充分測試再部署主網
6. **Gas 優化**：大規模使用前考慮 Gas 優化

## 🔗 相關資源

- [OpenZeppelin Contracts](https://docs.openzeppelin.com/contracts)
- [Hardhat Documentation](https://hardhat.org/docs)
- [Solidity Documentation](https://docs.soliditylang.org)
- [Chainlink VRF](https://docs.chain.link/vrf/v2/introduction)

## 📄 許可證

MIT License

## 🤝 貢獻

歡迎提交 Issue 和 Pull Request！

## 📧 聯繫方式

如有問題或建議，請通過以下方式聯繫：

- GitHub Issues: [項目 Issues](https://github.com/your-repo/GameFi2048/issues)
- Email: your-email@example.com

---

**免責聲明**：本項目僅供學習和研究使用。在生產環境部署前，請務必進行專業的安全審計。

