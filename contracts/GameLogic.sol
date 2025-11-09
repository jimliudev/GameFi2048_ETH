// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";
import "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/access/AccessControlUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/utils/PausableUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/utils/ReentrancyGuardUpgradeable.sol";
import "./interfaces/IGameVault.sol";

/**
 * @title GameLogic
 * @notice 遊戲核心邏輯合約，處理遊戲玩法和獎勵分發
 * @dev 通過 IGameVault 接口與 GameVault 合約互動
 * 
 * 本合約示範了一個簡單的賭博遊戲機制：
 * - 玩家下注後，有 50% 機率獲勝（實際遊戲應使用 Chainlink VRF 等可驗證隨機數）
 * - 獲勝時，玩家獲得 2 倍下注金額
 * - 失敗時，下注金額歸遊戲所有
 */
contract GameLogic is 
    Initializable,
    UUPSUpgradeable,
    AccessControlUpgradeable,
    PausableUpgradeable,
    ReentrancyGuardUpgradeable
{
    /// @notice 遊戲操作者角色的標識符
    bytes32 public constant GAME_OPERATOR_ROLE = keccak256("GAME_OPERATOR_ROLE");
    
    /// @notice 升級者角色的標識符
    bytes32 public constant UPGRADER_ROLE = keccak256("UPGRADER_ROLE");

    /// @notice GameVault 合約接口
    IGameVault public gameVault;

    /// @notice 最小下注金額
    uint256 public minBetAmount;

    /// @notice 最大下注金額
    uint256 public maxBetAmount;

    /// @notice 遊戲總場次
    uint256 public totalGamesPlayed;

    /// @notice 遊戲總下注金額
    uint256 public totalWagered;

    /// @notice 遊戲總獎勵發放金額
    uint256 public totalRewardsPaid;

    // ========== 事件 ==========

    /// @notice 當玩家參與遊戲時觸發
    event GamePlayed(
        address indexed player,
        uint256 indexed gameId,
        uint256 betAmount,
        bool won,
        uint256 payout
    );

    /// @notice 當 Vault 地址更新時觸發
    event VaultAddressUpdated(address indexed oldVault, address indexed newVault);

    /// @notice 當下注限額更新時觸發
    event BetLimitsUpdated(uint256 minBet, uint256 maxBet);

    /// @custom:oz-upgrades-unsafe-allow constructor
    constructor() {
        _disableInitializers();
    }

    /**
     * @notice 初始化 GameLogic 合約
     * @param _admin 管理員地址
     * @param _vaultAddress GameVault 合約地址
     * @param _minBetAmount 最小下注金額
     * @param _maxBetAmount 最大下注金額
     */
    function initialize(
        address _admin,
        address _vaultAddress,
        uint256 _minBetAmount,
        uint256 _maxBetAmount
    ) public initializer {
        require(_admin != address(0), "GameLogic: admin is zero address");
        require(_vaultAddress != address(0), "GameLogic: vault is zero address");
        require(_minBetAmount > 0, "GameLogic: min bet must be greater than 0");
        require(_maxBetAmount >= _minBetAmount, "GameLogic: max bet must be >= min bet");

        __UUPSUpgradeable_init();
        __AccessControl_init();
        __Pausable_init();
        __ReentrancyGuard_init();

        gameVault = IGameVault(_vaultAddress);
        minBetAmount = _minBetAmount;
        maxBetAmount = _maxBetAmount;

        // 授予管理員所有核心角色
        _grantRole(DEFAULT_ADMIN_ROLE, _admin);
        _grantRole(GAME_OPERATOR_ROLE, _admin);
        _grantRole(UPGRADER_ROLE, _admin);
    }

    // ========== 遊戲邏輯函數 ==========

    /**
     * @notice 玩家參與遊戲
     * @param _betAmount 下注金額
     * @return won 是否獲勝
     * @return payout 獎勵金額
     * 
     * @dev 這是一個範例遊戲邏輯，實際遊戲應該：
     * 1. 使用 Chainlink VRF 獲取可驗證的隨機數
     * 2. 實現更複雜的遊戲規則
     * 3. 添加遊戲冷卻期和反作弊機制
     * 4. 實現資金池管理，確保有足夠的資金支付獎勵
     */
    function playGame(
        uint256 _betAmount
    ) external whenNotPaused nonReentrant returns (bool won, uint256 payout) {
        address player = msg.sender;
        
        // 驗證下注金額
        require(_betAmount >= minBetAmount, "GameLogic: bet amount too low");
        require(_betAmount <= maxBetAmount, "GameLogic: bet amount too high");

        // 驗證玩家在 Vault 中有足夠的餘額
        require(
            gameVault.balanceOf(player) >= _betAmount,
            "GameLogic: insufficient vault balance"
        );

        // 從玩家的 Vault 餘額中扣除下注金額
        gameVault.spend(player, _betAmount);

        // 遊戲邏輯：簡單的隨機數生成（僅用於示範，不安全！）
        // 生產環境應使用 Chainlink VRF
        uint256 randomNumber = _generatePseudoRandomNumber(player, totalGamesPlayed);
        won = randomNumber % 2 == 0; // 50% 獲勝機率

        // 計算獎勵
        if (won) {
            payout = _betAmount * 2; // 獲勝時獲得 2 倍下注金額
            gameVault.credit(player, payout);
            totalRewardsPaid += payout;
        } else {
            payout = 0;
        }

        // 更新統計數據
        totalGamesPlayed++;
        totalWagered += _betAmount;

        emit GamePlayed(player, totalGamesPlayed, _betAmount, won, payout);

        return (won, payout);
    }

    /**
     * @notice 批量遊戲（用於特殊活動）
     * @param _betAmount 每局下注金額
     * @param _rounds 遊戲局數
     * @return wins 獲勝次數
     * @return totalPayout 總獎勵金額
     */
    function playMultipleGames(
        uint256 _betAmount,
        uint256 _rounds
    ) external whenNotPaused nonReentrant returns (uint256 wins, uint256 totalPayout) {
        require(_rounds > 0 && _rounds <= 10, "GameLogic: rounds must be between 1 and 10");
        require(_betAmount >= minBetAmount, "GameLogic: bet amount too low");
        require(_betAmount <= maxBetAmount, "GameLogic: bet amount too high");

        address player = msg.sender;
        uint256 totalBet = _betAmount * _rounds;

        require(
            gameVault.balanceOf(player) >= totalBet,
            "GameLogic: insufficient vault balance for multiple rounds"
        );

        for (uint256 i = 0; i < _rounds; i++) {
            (bool won, uint256 payout) = _playSingleGame(player, _betAmount);
            if (won) {
                wins++;
                totalPayout += payout;
            }
        }

        return (wins, totalPayout);
    }

    /**
     * @notice 內部函數：執行單局遊戲
     */
    function _playSingleGame(
        address player,
        uint256 betAmount
    ) internal returns (bool won, uint256 payout) {
        gameVault.spend(player, betAmount);

        uint256 randomNumber = _generatePseudoRandomNumber(player, totalGamesPlayed);
        won = randomNumber % 2 == 0;

        if (won) {
            payout = betAmount * 2;
            gameVault.credit(player, payout);
            totalRewardsPaid += payout;
        }

        totalGamesPlayed++;
        totalWagered += betAmount;

        emit GamePlayed(player, totalGamesPlayed, betAmount, won, payout);

        return (won, payout);
    }

    /**
     * @notice 偽隨機數生成器（僅用於示範，不安全！）
     * @dev 生產環境必須使用 Chainlink VRF 或其他可驗證的隨機數來源
     */
    function _generatePseudoRandomNumber(
        address player,
        uint256 nonce
    ) internal view returns (uint256) {
        return uint256(
            keccak256(
                abi.encodePacked(
                    block.timestamp,
                    block.prevrandao, // 替代已棄用的 block.difficulty
                    player,
                    nonce
                )
            )
        );
    }

    // ========== 管理函數 ==========

    /**
     * @notice 設置 GameVault 地址
     * @param _vaultAddress 新的 Vault 地址
     * @dev 只有 DEFAULT_ADMIN_ROLE 可以調用
     */
    function setVaultAddress(
        address _vaultAddress
    ) external onlyRole(DEFAULT_ADMIN_ROLE) {
        require(_vaultAddress != address(0), "GameLogic: vault is zero address");
        require(_vaultAddress != address(gameVault), "GameLogic: same vault address");
        
        address oldVault = address(gameVault);
        gameVault = IGameVault(_vaultAddress);
        
        emit VaultAddressUpdated(oldVault, _vaultAddress);
    }

    /**
     * @notice 設置下注限額
     * @param _minBetAmount 最小下注金額
     * @param _maxBetAmount 最大下注金額
     */
    function setBetLimits(
        uint256 _minBetAmount,
        uint256 _maxBetAmount
    ) external onlyRole(GAME_OPERATOR_ROLE) {
        require(_minBetAmount > 0, "GameLogic: min bet must be greater than 0");
        require(_maxBetAmount >= _minBetAmount, "GameLogic: max bet must be >= min bet");
        
        minBetAmount = _minBetAmount;
        maxBetAmount = _maxBetAmount;
        
        emit BetLimitsUpdated(_minBetAmount, _maxBetAmount);
    }

    /**
     * @notice 暫停遊戲
     * @dev 只有 DEFAULT_ADMIN_ROLE 可以調用
     */
    function pause() external onlyRole(DEFAULT_ADMIN_ROLE) {
        _pause();
    }

    /**
     * @notice 恢復遊戲
     * @dev 只有 DEFAULT_ADMIN_ROLE 可以調用
     */
    function unpause() external onlyRole(DEFAULT_ADMIN_ROLE) {
        _unpause();
    }

    // ========== 查詢函數 ==========

    /**
     * @notice 查詢玩家在 Vault 中的餘額
     * @param _player 玩家地址
     * @return 餘額
     */
    function getPlayerVaultBalance(address _player) external view returns (uint256) {
        return gameVault.balanceOf(_player);
    }

    /**
     * @notice 獲取遊戲統計數據
     * @return _totalGames 總遊戲場次
     * @return _totalWagered 總下注金額
     * @return _totalRewards 總獎勵金額
     */
    function getGameStats() external view returns (
        uint256 _totalGames,
        uint256 _totalWagered,
        uint256 _totalRewards
    ) {
        return (totalGamesPlayed, totalWagered, totalRewardsPaid);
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

