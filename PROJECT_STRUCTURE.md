# GameFi2048 項目結構說明

## 📁 完整的項目結構

```
GameFi2048/
├── contracts/                      # 智能合約目錄
│   ├── GameToken.sol              # ERC-20 遊戲代幣合約
│   ├── GameVault.sol              # 資金庫合約
│   ├── GameLogic.sol              # 遊戲邏輯合約
│   └── interfaces/                # 合約接口
│       └── IGameVault.sol         # Vault 接口定義
│
├── script/                        # Foundry 部署腳本
│   └── Deploy.s.sol               # 主部署腳本
│
├── test/                          # Foundry 測試文件
│   ├── GameToken.t.sol            # GameToken 單元測試
│   ├── GameVault.t.sol            # GameVault 單元測試
│   └── GameLogic.t.sol            # GameLogic 單元測試
│
├── lib/                           # Foundry 依賴庫 (通過 git submodule 管理)
│   ├── forge-std/                 # Foundry 標準庫
│   ├── openzeppelin-contracts-upgradeable/  # OZ 可升級合約
│   └── openzeppelin-contracts/    # OZ 標準合約
│
├── out/                           # 編譯輸出目錄 (自動生成)
│   ├── GameToken.sol/
│   ├── GameVault.sol/
│   └── GameLogic.sol/
│
├── cache_forge/                   # Foundry 緩存 (自動生成)
│
├── deployments/                   # 部署記錄 (自動生成)
│   ├── 1.txt                      # 主網部署地址
│   ├── 11155111.txt              # Sepolia 測試網
│   └── ...
│
├── foundry.toml                   # Foundry 配置文件
├── remappings.txt                 # Import 路徑映射
├── .env.example                   # 環境變數範例
├── .env                           # 環境變數 (不提交到 Git)
├── .gitignore                     # Git 忽略文件
├── README.md                      # 項目說明文檔
├── ARCHITECTURE.md                # 架構設計文檔
└── PROJECT_STRUCTURE.md           # 本文件
```

---

## 📂 目錄詳細說明

### 1. `contracts/` - 智能合約目錄

這是項目的核心，包含所有 Solidity 智能合約。

#### 主要合約

**GameToken.sol** (100 行)
```
功能：可升級的 ERC-20 遊戲代幣
特性：
  - ERC20Upgradeable 標準實現
  - AccessControlUpgradeable 權限管理
  - UUPSUpgradeable 可升級模式
  - mint() 和 mintBatch() 鑄幣功能
角色：
  - MINTER_ROLE: 鑄幣權限
  - UPGRADER_ROLE: 升級權限
  - DEFAULT_ADMIN_ROLE: 管理員權限
```

**GameVault.sol** (263 行)
```
功能：中央資金庫，管理玩家存款和遊戲消費
特性：
  - Vault 模式設計
  - 內部餘額追蹤 (mapping)
  - 重入攻擊防護 (ReentrancyGuard)
  - 緊急暫停機制 (Pausable)
  - CEI 模式嚴格實現
核心函數：
  - deposit(): 玩家存款
  - withdraw(): 玩家提款
  - spend(): 遊戲扣款 (僅限遊戲合約)
  - credit(): 遊戲獎勵 (僅限遊戲合約)
角色：
  - GAME_LOGIC_ROLE: 遊戲合約專用
  - PAUSER_ROLE: 暫停權限
  - UPGRADER_ROLE: 升級權限
```

**GameLogic.sol** (338 行)
```
功能：遊戲核心邏輯
特性：
  - 與 Vault 解耦設計
  - 下注限額管理
  - 遊戲統計追蹤
  - 批量遊戲支持
核心函數：
  - playGame(): 單局遊戲
  - playMultipleGames(): 多局遊戲
  - setVaultAddress(): 設置 Vault 地址
  - setBetLimits(): 設置下注限額
注意：
  - 示例使用偽隨機數，生產需使用 Chainlink VRF
```

#### 接口目錄 `interfaces/`

**IGameVault.sol**
```solidity
interface IGameVault {
    function spend(address _user, uint256 _amount) external;
    function credit(address _user, uint256 _amount) external;
    function balanceOf(address _user) external view returns (uint256);
}
```
- 定義 GameVault 的核心接口
- 供 GameLogic 調用
- 便於未來擴展和測試

---

### 2. `script/` - 部署腳本目錄

**Deploy.s.sol**
```
功能：完整的系統部署腳本
流程：
  1. 部署 GameToken (實現 + 代理)
  2. 部署 GameVault (實現 + 代理)
  3. 部署 GameLogic (實現 + 代理)
  4. 配置權限
  5. 保存部署地址
使用：
  forge script script/Deploy.s.sol:DeployScript \
    --rpc-url $SEPOLIA_RPC_URL \
    --broadcast \
    --verify \
    -vvvv
```

**未來可擴展的腳本**
```
script/
├── Deploy.s.sol           # 主部署腳本
├── Upgrade.s.sol          # 升級腳本 (待創建)
├── SetupRoles.s.sol       # 權限配置腳本 (待創建)
└── Emergency.s.sol        # 緊急操作腳本 (待創建)
```

---

### 3. `test/` - 測試目錄

使用 Foundry 測試框架 (基於 DSTest 和 Forge Std)。

**GameToken.t.sol** - GameToken 單元測試
```
測試覆蓋：
  ✅ 初始化
  ✅ Mint 功能
  ✅ Batch mint
  ✅ ERC-20 標準功能
  ✅ 權限控制
  ✅ Fuzz 測試
  ✅ 版本查詢
```

**GameVault.t.sol** - GameVault 單元測試
```
測試覆蓋：
  ✅ 存款 (deposit)
  ✅ 提款 (withdraw)
  ✅ 遊戲扣款 (spend)
  ✅ 遊戲獎勵 (credit)
  ✅ 暫停機制
  ✅ 權限控制
  ✅ 完整遊戲流程
  ✅ Fuzz 測試
  ✅ 重入攻擊防護
```

**GameLogic.t.sol** - GameLogic 單元測試
```
測試覆蓋：
  ✅ 單局遊戲
  ✅ 多局遊戲
  ✅ 下注限額驗證
  ✅ 餘額不足處理
  ✅ 管理功能 (設置 Vault, 下注限額)
  ✅ 暫停機制
  ✅ 統計數據
  ✅ 壓力測試
  ✅ Fuzz 測試
```

**運行測試**
```bash
# 運行所有測試
forge test

# 運行特定測試文件
forge test --match-contract GameVaultTest

# 運行特定測試函數
forge test --match-test testDeposit

# 顯示詳細日誌
forge test -vvvv

# 查看測試覆蓋率
forge coverage

# 生成覆蓋率報告
forge coverage --report lcov
```

---

### 4. `lib/` - 依賴庫目錄

通過 Git Submodule 管理外部依賴。

**安裝依賴**
```bash
# 安裝 Forge 標準庫
forge install foundry-rs/forge-std --no-commit

# 安裝 OpenZeppelin 可升級合約
forge install OpenZeppelin/openzeppelin-contracts-upgradeable --no-commit

# 安裝 OpenZeppelin 標準合約
forge install OpenZeppelin/openzeppelin-contracts --no-commit
```

**更新依賴**
```bash
forge update
```

---

### 5. `out/` - 編譯輸出目錄

自動生成，包含編譯後的 ABI 和 Bytecode。

```
out/
├── GameToken.sol/
│   ├── GameToken.json         # 完整的編譯輸出
│   └── GameToken.metadata.json
├── GameVault.sol/
│   └── GameVault.json
└── GameLogic.sol/
    └── GameLogic.json
```

**使用編譯輸出**
```javascript
// 在前端或腳本中使用
const GameToken = require('./out/GameToken.sol/GameToken.json');
const abi = GameToken.abi;
const bytecode = GameToken.bytecode;
```

---

### 6. `deployments/` - 部署記錄目錄

自動生成，記錄各個網絡的部署地址。

```
deployments/
├── 1.txt                  # 主網 (Ethereum Mainnet)
├── 5.txt                  # Goerli 測試網
├── 11155111.txt          # Sepolia 測試網
├── 137.txt               # Polygon 主網
└── 80001.txt             # Mumbai 測試網
```

**文件內容示例**
```
GameToken Proxy: 0x1234567890123456789012345678901234567890
GameVault Proxy: 0x2345678901234567890123456789012345678901
GameLogic Proxy: 0x3456789012345678901234567890123456789012
```

---

### 7. 配置文件

#### `foundry.toml`
Foundry 的主配置文件，定義：
- 編譯器版本和優化設置
- 測試配置 (fuzz 次數、詳細程度)
- RPC 端點
- Etherscan API 密鑰
- Import 路徑映射

#### `remappings.txt`
Import 路徑映射，簡化導入：
```
@openzeppelin/contracts-upgradeable/=lib/openzeppelin-contracts-upgradeable/contracts/
@openzeppelin/contracts/=lib/openzeppelin-contracts/contracts/
```

使用示例：
```solidity
// 不需要寫完整路徑
import "@openzeppelin/contracts-upgradeable/token/ERC20/ERC20Upgradeable.sol";
```

#### `.env` / `.env.example`
環境變數配置：
- 私鑰
- RPC URLs
- API Keys
- 部署參數

---

## 🚀 工作流程

### 開發流程

```bash
# 1. 初始化項目
forge init

# 2. 安裝依賴
forge install foundry-rs/forge-std --no-commit
forge install OpenZeppelin/openzeppelin-contracts-upgradeable --no-commit

# 3. 編寫合約
# 在 contracts/ 目錄下編寫 Solidity 代碼

# 4. 編譯
forge build

# 5. 編寫測試
# 在 test/ 目錄下編寫測試

# 6. 運行測試
forge test -vv

# 7. 查看覆蓋率
forge coverage
```

### 部署流程

```bash
# 1. 配置環境變數
cp .env.example .env
# 編輯 .env 填入配置

# 2. 在本地測試部署
forge script script/Deploy.s.sol --fork-url $SEPOLIA_RPC_URL

# 3. 實際部署到測試網
forge script script/Deploy.s.sol:DeployScript \
  --rpc-url $SEPOLIA_RPC_URL \
  --broadcast \
  --verify \
  -vvvv

# 4. 驗證合約（如果自動驗證失敗）
forge verify-contract <CONTRACT_ADDRESS> \
  contracts/GameToken.sol:GameToken \
  --chain-id 11155111 \
  --watch
```

### 升級流程

```bash
# 1. 編寫新版本合約 (GameVaultV2.sol)

# 2. 編寫升級腳本

# 3. 測試升級
forge script script/Upgrade.s.sol --fork-url $MAINNET_RPC_URL

# 4. 執行升級
forge script script/Upgrade.s.sol \
  --rpc-url $MAINNET_RPC_URL \
  --broadcast \
  --verify
```

---

## 📊 項目統計

### 代碼行數
```
GameToken.sol:    100 行
GameVault.sol:    263 行
GameLogic.sol:    338 行
IGameVault.sol:    27 行
────────────────────────
總計:             728 行
```

### 測試覆蓋
```
GameToken.t.sol:   ~200 行 (15 個測試)
GameVault.t.sol:   ~350 行 (25 個測試)
GameLogic.t.sol:   ~400 行 (20 個測試)
────────────────────────
總計:             ~950 行 (60+ 測試)
```

---

## 🔧 推薦的開發工具

### VS Code 擴展
- **Solidity** by Juan Blanco
- **Solidity Visual Developer** by tintinweb
- **Prettier - Code formatter**

### VS Code 配置 (.vscode/settings.json)
```json
{
  "solidity.packageDefaultDependenciesContractsDirectory": "contracts",
  "solidity.packageDefaultDependenciesDirectory": "lib",
  "solidity.compileUsingRemoteVersion": "v0.8.20",
  "solidity.formatter": "forge",
  "editor.formatOnSave": true
}
```

---

## 📝 命名規範

### 文件命名
- 合約文件：PascalCase (GameToken.sol)
- 測試文件：PascalCase + .t.sol (GameToken.t.sol)
- 腳本文件：PascalCase + .s.sol (Deploy.s.sol)
- 接口文件：I + PascalCase (IGameVault.sol)

### 代碼命名
- 合約名：PascalCase (GameToken)
- 函數名：camelCase (playGame)
- 變數名：camelCase (minBetAmount)
- 常量：UPPER_SNAKE_CASE (MINTER_ROLE)
- 私有變數：_camelCase (_amount)
- 事件：PascalCase (GamePlayed)

---

## 🎯 未來擴展建議

### 新合約
```
contracts/
├── GameToken.sol
├── GameVault.sol
├── GameLogic.sol
├── GameLogicV2.sol        # 新遊戲邏輯
├── NFTReward.sol          # NFT 獎勵系統
├── Staking.sol            # 質押系統
└── Governance.sol         # 治理系統
```

### 新腳本
```
script/
├── Deploy.s.sol
├── Upgrade.s.sol          # 升級腳本
├── Migrate.s.sol          # 數據遷移
├── Emergency.s.sol        # 緊急操作
└── Airdrop.s.sol          # 空投腳本
```

### 新測試
```
test/
├── integration/           # 集成測試
├── fuzz/                  # Fuzz 測試
└── invariant/             # 不變量測試
```

---

**文檔版本**：1.0.0  
**框架**：Foundry  
**Solidity 版本**：0.8.20  
**最後更新**：2024

