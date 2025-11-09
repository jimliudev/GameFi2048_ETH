# GameFi2048 架構說明文檔

## 目錄

1. [系統架構概述](#系統架構概述)
2. [合約協同工作機制](#合約協同工作機制)
3. [關鍵安全檢查](#關鍵安全檢查)
4. [資料流向分析](#資料流向分析)
5. [權限管理體系](#權限管理體系)
6. [可升級性設計](#可升級性設計)
7. [最佳實踐](#最佳實踐)

---

## 系統架構概述

GameFi2048 採用「Vault 模式」設計，將資金管理與遊戲邏輯完全分離，形成一個安全、可擴展的 GameFi 平台架構。

### 核心設計理念

```
分離關注點 (Separation of Concerns)
├── 代幣層：GameToken（資產定義）
├── 資金層：GameVault（資金托管）
└── 邏輯層：GameLogic（業務邏輯）
```

### 架構優勢

1. **安全性增強**：資金與邏輯分離，降低攻擊面
2. **Gas 優化**：遊戲內交易只需更新狀態，無需頻繁 ERC-20 轉賬
3. **可擴展性**：新遊戲模組可輕鬆接入
4. **可升級性**：各層獨立升級，互不影響
5. **審計友好**：資金流向清晰，易於追蹤和審計

---

## 合約協同工作機制

### 1. 完整的玩家遊戲流程

```mermaid
sequenceDiagram
    participant Player as 玩家錢包
    participant Token as GameToken
    participant Vault as GameVault
    participant Logic as GameLogic

    Note over Player,Logic: 階段 1: 獲取代幣
    Player->>Token: 從交易所購買或領取空投
    Token-->>Player: 代幣餘額增加

    Note over Player,Logic: 階段 2: 存入資金庫
    Player->>Token: approve(Vault, amount)
    Token-->>Player: 批准成功
    Player->>Vault: deposit(amount)
    Vault->>Token: transferFrom(Player, Vault, amount)
    Vault->>Vault: balances[Player] += amount
    Vault-->>Player: Deposited 事件

    Note over Player,Logic: 階段 3: 玩遊戲
    Player->>Logic: playGame(betAmount)
    Logic->>Vault: spend(Player, betAmount)
    Vault->>Vault: balances[Player] -= betAmount
    Vault-->>Logic: Spent 事件
    Logic->>Logic: 執行遊戲邏輯（擲骰子）
    
    alt 玩家獲勝
        Logic->>Vault: credit(Player, reward)
        Vault->>Vault: balances[Player] += reward
        Vault-->>Logic: Credited 事件
        Logic-->>Player: GamePlayed(won=true)
    else 玩家失敗
        Logic-->>Player: GamePlayed(won=false)
    end

    Note over Player,Logic: 階段 4: 提取獎勵
    Player->>Vault: withdraw(amount)
    Vault->>Vault: balances[Player] -= amount
    Vault->>Token: transfer(Player, amount)
    Vault-->>Player: Withdrawn 事件
```

### 2. 詳細交互說明

#### 階段 1：代幣獲取
- 玩家通過交易所、空投或其他方式獲得 GameToken
- 此階段僅涉及 GameToken 合約

#### 階段 2：存入資金庫
```solidity
// 玩家操作流程
1. gameToken.approve(gameVault, amount);  // 批准 Vault 轉移代幣
2. gameVault.deposit(amount);             // 存入資金庫

// Vault 內部處理
function deposit(uint256 _amount) external {
    // 1. 驗證：金額 > 0
    require(_amount > 0, "Amount must be greater than 0");
    
    // 2. 更新狀態（Effects）
    balances[msg.sender] += _amount;
    
    // 3. 外部調用（Interactions）
    gameToken.safeTransferFrom(msg.sender, address(this), _amount);
    
    // 4. 觸發事件
    emit Deposited(msg.sender, _amount, balances[msg.sender]);
}
```

**關鍵點**：
- 使用 `safeTransferFrom` 確保代幣轉移成功
- 先更新狀態，後外部調用（CEI 模式）
- 事件記錄完整的狀態變更

#### 階段 3：遊戲消費
```solidity
// 玩家調用遊戲合約
gameLogic.playGame(betAmount);

// GameLogic 內部處理
function playGame(uint256 _betAmount) external {
    // 1. 驗證下注金額
    require(_betAmount >= minBetAmount && _betAmount <= maxBetAmount);
    
    // 2. 從 Vault 扣除賭注
    gameVault.spend(msg.sender, _betAmount);
    
    // 3. 執行遊戲邏輯
    bool won = _executeGameLogic();
    
    // 4. 如果獲勝，發放獎勵
    if (won) {
        uint256 reward = _betAmount * 2;
        gameVault.credit(msg.sender, reward);
    }
}

// GameVault.spend() 內部處理
function spend(address _user, uint256 _amount) 
    external 
    onlyRole(GAME_LOGIC_ROLE)  // 只有遊戲合約能調用
{
    require(balances[_user] >= _amount, "Insufficient balance");
    balances[_user] -= _amount;
    emit Spent(_user, _amount, balances[_user]);
}
```

**關鍵點**：
- `spend` 和 `credit` 只能被擁有 `GAME_LOGIC_ROLE` 的合約調用
- 所有餘額操作都在 Vault 內部完成，無需 ERC-20 轉賬
- 節省 Gas，提高效率

#### 階段 4：提取獎勵
```solidity
// 玩家提取代幣
gameVault.withdraw(amount);

// Vault 內部處理（嚴格 CEI 模式）
function withdraw(uint256 _amount) external nonReentrant {
    // Checks: 檢查餘額
    require(_amount > 0, "Amount must be greater than 0");
    require(balances[msg.sender] >= _amount, "Insufficient balance");
    
    // Effects: 先更新狀態
    balances[msg.sender] -= _amount;
    
    // Interactions: 最後外部調用
    gameToken.safeTransfer(msg.sender, _amount);
    
    emit Withdrawn(msg.sender, _amount, balances[msg.sender]);
}
```

**關鍵點**：
- 使用 `nonReentrant` 防止重入攻擊
- 嚴格遵守 CEI 模式
- 先扣除餘額，後轉賬

---

## 關鍵安全檢查

### 1. 重入攻擊防護

#### 威脅場景
惡意合約可能在接收代幣時回調 `withdraw`，企圖多次提取資金。

#### 防護措施
```solidity
function withdraw(uint256 _amount) 
    external 
    whenNotPaused 
    nonReentrant  // ← 防護層 1
{
    require(balances[msg.sender] >= _amount);
    
    // Effects: 先更新狀態（防護層 2）
    balances[msg.sender] -= _amount;
    
    // Interactions: 最後外部調用
    gameToken.safeTransfer(msg.sender, _amount);
}
```

**雙重防護**：
1. `nonReentrant` 修飾符：使用互斥鎖，函數執行期間不能再次進入
2. CEI 模式：先更新狀態，即使重入也無法通過餘額檢查

### 2. 權限控制機制

#### 權限矩陣

| 角色 / 函數 | deposit | withdraw | spend | credit | mint | pause |
|------------|---------|----------|-------|--------|------|-------|
| 普通玩家 | ✅ | ✅ | ❌ | ❌ | ❌ | ❌ |
| GAME_LOGIC_ROLE | ❌ | ❌ | ✅ | ✅ | ❌ | ❌ |
| MINTER_ROLE | ❌ | ❌ | ❌ | ❌ | ✅ | ❌ |
| PAUSER_ROLE | ❌ | ❌ | ❌ | ❌ | ❌ | ✅ |
| DEFAULT_ADMIN_ROLE | ✅ | ✅ | ❌ | ❌ | ❌ | ✅ |

#### 實現方式
```solidity
// 使用 OpenZeppelin AccessControl
bytes32 public constant GAME_LOGIC_ROLE = keccak256("GAME_LOGIC_ROLE");

function spend(address _user, uint256 _amount) 
    external 
    onlyRole(GAME_LOGIC_ROLE)  // 只有遊戲合約能調用
{
    // ...
}

// 初始化時授予權限
function initialize(..., address _gameLogicContract) public initializer {
    _grantRole(GAME_LOGIC_ROLE, _gameLogicContract);
}
```

### 3. Checks-Effects-Interactions (CEI) 模式

#### 標準實現
```solidity
function withdraw(uint256 _amount) external {
    // ========== CHECKS ==========
    // 檢查所有前置條件
    require(_amount > 0, "Amount must be greater than 0");
    require(balances[msg.sender] >= _amount, "Insufficient balance");
    require(!paused(), "Contract is paused");
    
    // ========== EFFECTS ==========
    // 更新所有內部狀態
    balances[msg.sender] -= _amount;
    uint256 newBalance = balances[msg.sender];
    
    // ========== INTERACTIONS ==========
    // 最後進行外部調用
    gameToken.safeTransfer(msg.sender, _amount);
    
    // 觸發事件（可選，放在最後）
    emit Withdrawn(msg.sender, _amount, newBalance);
}
```

#### 為什麼重要
```solidity
// ❌ 錯誤示範（先轉賬後扣餘額）
function withdrawWrong(uint256 _amount) external {
    require(balances[msg.sender] >= _amount);
    
    // 外部調用在前
    gameToken.safeTransfer(msg.sender, _amount);
    
    // 狀態更新在後（危險！）
    balances[msg.sender] -= _amount;
    // 如果 transfer 回調，此時餘額還未扣除，可能被重入
}

// ✅ 正確示範
function withdrawCorrect(uint256 _amount) external nonReentrant {
    require(balances[msg.sender] >= _amount);
    
    // 先扣餘額
    balances[msg.sender] -= _amount;
    
    // 後轉賬
    gameToken.safeTransfer(msg.sender, _amount);
}
```

### 4. 輸入驗證

#### 完整的驗證清單
```solidity
function deposit(uint256 _amount) external {
    // ✅ 金額驗證
    require(_amount > 0, "Amount must be greater than 0");
    
    // ✅ 狀態驗證
    require(!paused(), "Contract is paused");
    
    // ✅ 隱式：msg.sender 不可能是 address(0)
    
    // ✅ 檢查用戶是否有足夠的代幣（由 transferFrom 隱式檢查）
    // ✅ 檢查用戶是否批准了足夠的額度（由 transferFrom 隱式檢查）
    
    balances[msg.sender] += _amount;
    gameToken.safeTransferFrom(msg.sender, address(this), _amount);
}

function spend(address _user, uint256 _amount) external {
    // ✅ 地址驗證
    require(_user != address(0), "User is zero address");
    
    // ✅ 金額驗證
    require(_amount > 0, "Amount must be greater than 0");
    
    // ✅ 餘額驗證
    require(balances[_user] >= _amount, "Insufficient balance");
    
    // ✅ 權限驗證（由 onlyRole 修飾符完成）
    
    balances[_user] -= _amount;
}
```

### 5. 緊急暫停機制

#### 實現方式
```solidity
// 繼承 Pausable
contract GameVault is PausableUpgradeable {
    
    // 所有關鍵函數都加上 whenNotPaused
    function deposit(uint256 _amount) 
        external 
        whenNotPaused  // ← 暫停時無法調用
    {
        // ...
    }
    
    // 管理員可以暫停
    function pause() external onlyRole(PAUSER_ROLE) {
        _pause();
    }
    
    // 管理員可以恢復
    function unpause() external onlyRole(PAUSER_ROLE) {
        _unpause();
    }
}
```

#### 使用場景
- 發現安全漏洞時立即暫停
- 進行合約升級時暫停操作
- 處理緊急事件時凍結資金流動

### 6. SafeERC20 使用

#### 為什麼需要 SafeERC20
```solidity
// 某些代幣的 transfer 不返回 bool 值，或返回錯誤的值
// 直接調用可能導致靜默失敗

// ❌ 不安全
token.transferFrom(from, to, amount);  // 如果失敗，不會 revert

// ✅ 安全
using SafeERC20Upgradeable for IERC20Upgradeable;
token.safeTransferFrom(from, to, amount);  // 失敗會 revert
```

---

## 資料流向分析

### 1. 代幣流向

```
外部世界 → GameToken → GameVault → GameLogic 內部記賬
                          ↓
                     玩家內部餘額
                          ↓
                  GameVault → GameToken → 玩家錢包
```

### 2. 餘額追蹤

#### 三層餘額
```solidity
// 層 1: ERC-20 餘額（玩家錢包）
uint256 walletBalance = gameToken.balanceOf(player);

// 層 2: Vault 合約的總持倉
uint256 vaultTotal = gameToken.balanceOf(address(gameVault));

// 層 3: 玩家在 Vault 的內部餘額
uint256 playerVaultBalance = gameVault.balanceOf(player);
```

#### 不變量 (Invariant)
```solidity
// 重要不變量：Vault 的總持倉 >= 所有玩家內部餘額之和
assert(
    gameToken.balanceOf(address(gameVault)) >= 
    sum(gameVault.balanceOf(player) for all players)
);
```

### 3. 事件追蹤

所有資金變動都會觸發事件：

```solidity
// Vault 事件
event Deposited(address indexed user, uint256 amount, uint256 newBalance);
event Withdrawn(address indexed user, uint256 amount, uint256 newBalance);
event Spent(address indexed user, uint256 amount, uint256 newBalance);
event Credited(address indexed user, uint256 amount, uint256 newBalance);

// GameLogic 事件
event GamePlayed(
    address indexed player,
    uint256 indexed gameId,
    uint256 betAmount,
    bool won,
    uint256 payout
);
```

---

## 權限管理體系

### 1. 角色定義

#### GameToken.sol
```solidity
DEFAULT_ADMIN_ROLE   // 0x00...00 (內建)
├── 管理所有角色
└── 可授予/撤銷其他角色

MINTER_ROLE          // keccak256("MINTER_ROLE")
├── 鑄造新代幣
└── 用於初始分發和獎勵發放

UPGRADER_ROLE        // keccak256("UPGRADER_ROLE")
└── 授權合約升級
```

#### GameVault.sol
```solidity
DEFAULT_ADMIN_ROLE
├── 管理所有角色
└── 更新關鍵配置（如代幣地址）

GAME_LOGIC_ROLE      // keccak256("GAME_LOGIC_ROLE")
├── 調用 spend()
├── 調用 credit()
└── ⚠️ 最關鍵的角色，只授予受信任的遊戲合約

PAUSER_ROLE          // keccak256("PAUSER_ROLE")
├── pause()
└── unpause()

UPGRADER_ROLE
└── 授權合約升級
```

#### GameLogic.sol
```solidity
DEFAULT_ADMIN_ROLE
├── 管理所有角色
├── 設置 Vault 地址
└── 暫停/恢復遊戲

GAME_OPERATOR_ROLE   // keccak256("GAME_OPERATOR_ROLE")
└── 設置遊戲參數（如下注限額）

UPGRADER_ROLE
└── 授權合約升級
```

### 2. 權限初始化流程

```solidity
// 部署腳本中的權限設置
async function setupRoles() {
    // 1. GameToken: 授予 Vault MINTER_ROLE（如果需要）
    await gameToken.grantRole(MINTER_ROLE, gameVault.address);
    
    // 2. GameVault: 授予 GameLogic GAME_LOGIC_ROLE
    await gameVault.grantRole(GAME_LOGIC_ROLE, gameLogic.address);
    
    // 3. 授予多簽錢包管理員權限
    await gameVault.grantRole(DEFAULT_ADMIN_ROLE, multiSigWallet);
    
    // 4. 授予運營團隊 PAUSER_ROLE
    await gameVault.grantRole(PAUSER_ROLE, operatorAddress);
    
    // 5. 撤銷部署者的臨時權限（可選）
    await gameVault.renounceRole(DEFAULT_ADMIN_ROLE, deployer.address);
}
```

### 3. 權限管理最佳實踐

#### 多簽錢包
```solidity
// 關鍵角色應由多簽錢包持有
DEFAULT_ADMIN_ROLE → Gnosis Safe (3/5 多簽)
UPGRADER_ROLE → Gnosis Safe (4/7 多簽)
```

#### 時間鎖
```solidity
// 敏感操作使用時間鎖
Timelock Controller (48h delay)
└── UPGRADER_ROLE
```

---

## 可升級性設計

### 1. UUPS 模式

#### 架構
```
用戶/其他合約
    ↓
ERC1967Proxy (代理合約，不可升級)
    ↓
GameVault V1 (實現合約，可升級)
    ↓
GameVault V2 (新實現合約)
```

#### 升級流程
```solidity
// 1. 部署新實現合約
GameVaultV2 newImplementation = new GameVaultV2();

// 2. 調用代理的 upgradeTo 函數
// 此函數在 UUPSUpgradeable 中定義，由 _authorizeUpgrade 保護
proxy.upgradeTo(address(newImplementation));

// 3. 代理內部更新實現地址
// 所有調用將路由到新實現
```

#### 授權機制
```solidity
contract GameVault is UUPSUpgradeable {
    bytes32 public constant UPGRADER_ROLE = keccak256("UPGRADER_ROLE");
    
    // 只有 UPGRADER_ROLE 可以升級
    function _authorizeUpgrade(address newImplementation) 
        internal 
        override 
        onlyRole(UPGRADER_ROLE) 
    {}
}
```

### 2. 存儲布局

#### 重要規則
```solidity
// ✅ 可以添加新變數
contract GameVaultV1 {
    IERC20Upgradeable public gameToken;  // slot 0
    mapping(address => uint256) internal balances;  // slot 1
}

contract GameVaultV2 {
    IERC20Upgradeable public gameToken;  // slot 0 (不變)
    mapping(address => uint256) internal balances;  // slot 1 (不變)
    uint256 public newVariable;  // slot 2 (新增，OK)
}

// ❌ 不能改變現有變數順序
contract GameVaultV2Wrong {
    mapping(address => uint256) internal balances;  // slot 0 (錯誤！)
    IERC20Upgradeable public gameToken;  // slot 1 (錯誤！)
}

// ❌ 不能改變變數類型
contract GameVaultV2Wrong {
    IERC20Upgradeable public gameToken;  // slot 0
    mapping(address => uint128) internal balances;  // slot 1 (錯誤！類型改變)
}
```

### 3. 版本管理

```solidity
contract GameVault {
    function version() external pure returns (string memory) {
        return "1.0.0";
    }
}

contract GameVaultV2 {
    function version() external pure returns (string memory) {
        return "2.0.0";
    }
    
    // 新功能
    function newFeature() external {
        // ...
    }
}
```

---

## 最佳實踐

### 1. 部署前檢查清單

#### 安全審計
- [ ] 完成專業安全審計
- [ ] 修復所有高危和中危問題
- [ ] 運行 Slither、Mythril 等自動化工具
- [ ] 進行模糊測試（Fuzzing）

#### 測試覆蓋
- [ ] 單元測試覆蓋率 > 90%
- [ ] 集成測試覆蓋所有關鍵流程
- [ ] 測試所有邊界情況
- [ ] 測試權限控制
- [ ] 測試緊急暫停機制

#### 配置檢查
- [ ] 所有角色正確授予
- [ ] 多簽錢包配置正確
- [ ] 時間鎖參數合理
- [ ] 遊戲參數（最小/最大下注）合理
- [ ] Gas 價格設置合理

### 2. 運營監控

#### 關鍵指標
```javascript
// 1. 資金安全指標
const vaultBalance = await gameToken.balanceOf(gameVault.address);
const totalInternalBalance = await calculateTotalInternalBalances();
assert(vaultBalance >= totalInternalBalance);  // 不變量檢查

// 2. 業務指標
const totalGames = await gameLogic.totalGamesPlayed();
const totalWagered = await gameLogic.totalWagered();
const totalRewards = await gameLogic.totalRewardsPaid();
const houseEdge = (totalWagered - totalRewards) / totalWagered;

// 3. 異常檢測
const largeWithdrawals = await detectLargeWithdrawals();  // 監控大額提現
const suspiciousGames = await detectSuspiciousPatterns();  // 監控異常遊戲模式
```

#### 事件監聽
```javascript
// 監聽所有關鍵事件
gameVault.on("Withdrawn", (user, amount, balance) => {
    if (amount > LARGE_WITHDRAWAL_THRESHOLD) {
        alertAdmin(`Large withdrawal: ${user} - ${amount}`);
    }
});

gameVault.on("Paused", () => {
    alertAllUsers("System paused for maintenance");
});
```

### 3. 緊急響應計劃

#### 場景 1：發現安全漏洞
```javascript
// 1. 立即暫停所有合約
await gameVault.pause();
await gameLogic.pause();

// 2. 通知用戶和社區
announceEmergency("Security issue detected, system paused");

// 3. 分析問題並準備修復
const fix = await prepareSecurityFix();

// 4. 部署補丁或升級合約
await upgradeContracts(fix);

// 5. 恢復運營
await gameVault.unpause();
await gameLogic.unpause();
```

#### 場景 2：合約升級
```javascript
// 1. 提前通知（至少 24 小時）
announceUpgrade("System upgrade scheduled for...");

// 2. 暫停合約
await pauseAllContracts();

// 3. 執行升級
await upgradeContracts();

// 4. 驗證升級
await verifyUpgrade();

// 5. 恢復運營
await unpauseAllContracts();

// 6. 通知完成
announceUpgradeComplete();
```

### 4. Gas 優化建議

#### 批量操作
```solidity
// ✅ 使用批量操作減少交易數
function mintBatch(address[] calldata recipients, uint256[] calldata amounts) 
    external 
{
    for (uint256 i = 0; i < recipients.length; i++) {
        _mint(recipients[i], amounts[i]);
    }
}
```

#### 打包參數
```solidity
// ✅ 使用 struct 打包參數
struct GameParams {
    uint256 betAmount;
    uint8 gameType;
    bytes32 seed;
}

function playGame(GameParams calldata params) external {
    // ...
}
```

#### 使用事件代替存儲
```solidity
// ❌ 存儲歷史記錄（昂貴）
struct GameHistory {
    uint256 timestamp;
    uint256 betAmount;
    bool won;
}
GameHistory[] public history;

// ✅ 使用事件（便宜）
event GamePlayed(
    address indexed player,
    uint256 timestamp,
    uint256 betAmount,
    bool won
);
```

---

## 總結

GameFi2048 採用的 Vault 模式架構具有以下特點：

### ✅ 安全性
- 多層防護機制（重入保護、CEI 模式、權限控制）
- 緊急暫停機制
- 完整的輸入驗證

### ✅ 可維護性
- 合約職責清晰分離
- UUPS 可升級設計
- 詳細的事件記錄

### ✅ 可擴展性
- 新遊戲模組易於接入
- 權限體系靈活配置
- 支持多種遊戲類型

### ✅ 效率
- Gas 優化設計
- 內部記賬減少鏈上交易
- 批量操作支持

---

**文檔版本**：1.0.0  
**最後更新**：2024  
**維護者**：GameFi2048 團隊

