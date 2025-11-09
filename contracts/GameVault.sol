// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";
import "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/access/AccessControlUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/utils/PausableUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/utils/ReentrancyGuardUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/token/ERC20/IERC20Upgradeable.sol";
import "@openzeppelin/contracts-upgradeable/token/ERC20/utils/SafeERC20Upgradeable.sol";
import "./interfaces/IGameVault.sol";

/**
 * @title GameVault
 * @notice GameFi 平台的核心資金庫合約，採用 Vault 模式
 * @dev 玩家必須先將代幣存入此合約，才能在遊戲中消費
 * 
 * 安全特性：
 * - 使用 ReentrancyGuard 防止重入攻擊
 * - 使用 Pausable 在緊急情況下暫停操作
 * - 使用 AccessControl 進行細粒度的權限管理
 * - 嚴格遵守 Checks-Effects-Interactions 模式
 * - 使用 SafeERC20 進行安全的代幣轉移
 */
contract GameVault is 
    Initializable,
    UUPSUpgradeable,
    AccessControlUpgradeable,
    PausableUpgradeable,
    ReentrancyGuardUpgradeable,
    IGameVault
{
    using SafeERC20Upgradeable for IERC20Upgradeable;

    /// @notice 遊戲邏輯合約角色的標識符
    bytes32 public constant GAME_LOGIC_ROLE = keccak256("GAME_LOGIC_ROLE");
    
    /// @notice 暫停者角色的標識符
    bytes32 public constant PAUSER_ROLE = keccak256("PAUSER_ROLE");
    
    /// @notice 升級者角色的標識符
    bytes32 public constant UPGRADER_ROLE = keccak256("UPGRADER_ROLE");

    /// @notice 遊戲代幣合約
    IERC20Upgradeable public gameToken;

    /// @notice 每個玩家在合約內的內部餘額
    /// @dev 使用 uint256 而非 uint26（uint26 可能是筆誤）
    mapping(address => uint256) internal balances;

    // ========== 事件 ==========

    /// @notice 當玩家存入代幣時觸發
    event Deposited(address indexed user, uint256 amount, uint256 newBalance);

    /// @notice 當玩家提取代幣時觸發
    event Withdrawn(address indexed user, uint256 amount, uint256 newBalance);

    /// @notice 當遊戲邏輯扣除玩家餘額時觸發
    event Spent(address indexed user, uint256 amount, uint256 newBalance);

    /// @notice 當遊戲邏輯增加玩家餘額時觸發
    event Credited(address indexed user, uint256 amount, uint256 newBalance);

    /// @notice 當遊戲代幣地址被更新時觸發
    event GameTokenUpdated(address indexed oldToken, address indexed newToken);

    /// @custom:oz-upgrades-unsafe-allow constructor
    constructor() {
        _disableInitializers();
    }

    /**
     * @notice 初始化 GameVault 合約
     * @param _token 遊戲代幣合約地址
     * @param _admin 管理員地址
     * @param _gameLogicContract 遊戲邏輯合約地址
     */
    function initialize(
        IERC20Upgradeable _token,
        address _admin,
        address _gameLogicContract
    ) public initializer {
        require(address(_token) != address(0), "GameVault: token is zero address");
        require(_admin != address(0), "GameVault: admin is zero address");
        require(_gameLogicContract != address(0), "GameVault: game logic is zero address");

        __UUPSUpgradeable_init();
        __AccessControl_init();
        __Pausable_init();
        __ReentrancyGuard_init();

        gameToken = _token;

        // 授予管理員所有核心角色
        _grantRole(DEFAULT_ADMIN_ROLE, _admin);
        _grantRole(PAUSER_ROLE, _admin);
        _grantRole(UPGRADER_ROLE, _admin);

        // 授予遊戲邏輯合約 GAME_LOGIC_ROLE
        _grantRole(GAME_LOGIC_ROLE, _gameLogicContract);
    }

    // ========== 用戶操作函數 ==========

    /**
     * @notice 玩家存入 GameToken 到資金庫
     * @param _amount 存入金額
     * @dev 需要玩家事先批准（approve）此合約可以轉移其代幣
     */
    function deposit(uint256 _amount) external whenNotPaused nonReentrant {
        require(_amount > 0, "GameVault: deposit amount must be greater than 0");
        
        address user = msg.sender;

        // Checks-Effects-Interactions 模式
        // Effects: 更新狀態
        balances[user] += _amount;
        uint256 newBalance = balances[user];

        // Interactions: 外部調用
        gameToken.safeTransferFrom(user, address(this), _amount);

        emit Deposited(user, _amount, newBalance);
    }

    /**
     * @notice 玩家從資金庫提取 GameToken
     * @param _amount 提取金額
     * @dev 嚴格遵守 Checks-Effects-Interactions 模式，使用 nonReentrant 防護
     */
    function withdraw(uint256 _amount) external whenNotPaused nonReentrant {
        require(_amount > 0, "GameVault: withdraw amount must be greater than 0");
        
        address user = msg.sender;
        
        // Checks: 檢查餘額是否充足
        require(balances[user] >= _amount, "GameVault: insufficient balance");

        // Effects: 先更新狀態
        balances[user] -= _amount;
        uint256 newBalance = balances[user];

        // Interactions: 最後進行外部調用
        gameToken.safeTransfer(user, _amount);

        emit Withdrawn(user, _amount, newBalance);
    }

    // ========== 遊戲邏輯調用函數 ==========

    /**
     * @notice 從用戶的內部餘額中扣除金額（遊戲消費）
     * @param _user 用戶地址
     * @param _amount 扣除金額
     * @dev 只有擁有 GAME_LOGIC_ROLE 的合約才能調用
     */
    function spend(
        address _user, 
        uint256 _amount
    ) external override onlyRole(GAME_LOGIC_ROLE) whenNotPaused {
        require(_user != address(0), "GameVault: user is zero address");
        require(_amount > 0, "GameVault: spend amount must be greater than 0");
        require(balances[_user] >= _amount, "GameVault: insufficient balance");

        balances[_user] -= _amount;
        uint256 newBalance = balances[_user];

        emit Spent(_user, _amount, newBalance);
    }

    /**
     * @notice 向用戶的內部餘額增加金額（遊戲獎勵）
     * @param _user 用戶地址
     * @param _amount 增加金額
     * @dev 只有擁有 GAME_LOGIC_ROLE 的合約才能調用
     */
    function credit(
        address _user, 
        uint256 _amount
    ) external override onlyRole(GAME_LOGIC_ROLE) whenNotPaused {
        require(_user != address(0), "GameVault: user is zero address");
        require(_amount > 0, "GameVault: credit amount must be greater than 0");

        balances[_user] += _amount;
        uint256 newBalance = balances[_user];

        emit Credited(_user, _amount, newBalance);
    }

    // ========== 查詢函數 ==========

    /**
     * @notice 查詢用戶的內部餘額
     * @param _user 用戶地址
     * @return 用戶餘額
     */
    function balanceOf(address _user) external view override returns (uint256) {
        return balances[_user];
    }

    /**
     * @notice 查詢合約持有的代幣總量
     * @return 合約的代幣餘額
     */
    function totalTokenBalance() external view returns (uint256) {
        return gameToken.balanceOf(address(this));
    }

    // ========== 管理函數 ==========

    /**
     * @notice 暫停合約（緊急情況使用）
     * @dev 只有擁有 PAUSER_ROLE 的地址才能調用
     */
    function pause() external onlyRole(PAUSER_ROLE) {
        _pause();
    }

    /**
     * @notice 恢復合約運行
     * @dev 只有擁有 PAUSER_ROLE 的地址才能調用
     */
    function unpause() external onlyRole(PAUSER_ROLE) {
        _unpause();
    }

    /**
     * @notice 更新遊戲代幣地址（謹慎使用）
     * @param _newToken 新的遊戲代幣地址
     * @dev 只有 DEFAULT_ADMIN_ROLE 可以調用，通常僅在代幣升級時使用
     */
    function setGameToken(
        IERC20Upgradeable _newToken
    ) external onlyRole(DEFAULT_ADMIN_ROLE) {
        require(address(_newToken) != address(0), "GameVault: new token is zero address");
        require(address(_newToken) != address(gameToken), "GameVault: same token address");
        
        address oldToken = address(gameToken);
        gameToken = _newToken;
        
        emit GameTokenUpdated(oldToken, address(_newToken));
    }

    /**
     * @notice 授權升級函數
     * @param newImplementation 新實現合約地址
     * @dev 只有擁有 UPGRADER_ROLE 的地址才能升級合約
     */
    function _authorizeUpgrade(
        address newImplementation
    ) internal override onlyRole(UPGRADER_ROLE) {}

    /**
     * @notice 返回合約版本
     * @return 版本字符串
     */
    function version() external pure returns (string memory) {
        return "1.0.0";
    }
}

