// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Test.sol";
import "../contracts/GameToken.sol";
import "../contracts/GameVault.sol";
import "../contracts/GameLogic.sol";
import "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";

/**
 * @title GameLogicTest
 * @notice GameLogic 合約的單元測試
 * 
 * 運行測試：
 *   forge test --match-contract GameLogicTest -vv
 */
contract GameLogicTest is Test {
    GameToken public token;
    GameVault public vault;
    GameLogic public gameLogic;
    
    address public admin;
    address public player1;
    address public player2;

    uint256 public constant MIN_BET = 1 ether;
    uint256 public constant MAX_BET = 100 ether;

    event GamePlayed(
        address indexed player,
        uint256 indexed gameId,
        uint256 betAmount,
        bool won,
        uint256 payout
    );

    function setUp() public {
        admin = makeAddr("admin");
        player1 = makeAddr("player1");
        player2 = makeAddr("player2");

        // 部署 GameToken
        GameToken tokenImpl = new GameToken();
        bytes memory tokenInitData = abi.encodeWithSelector(
            GameToken.initialize.selector,
            admin
        );
        ERC1967Proxy tokenProxy = new ERC1967Proxy(address(tokenImpl), tokenInitData);
        token = GameToken(address(tokenProxy));

        // 部署 GameVault（使用臨時地址）
        GameVault vaultImpl = new GameVault();
        bytes memory vaultInitData = abi.encodeWithSelector(
            GameVault.initialize.selector,
            address(token),
            admin,
            address(this)  // 臨時使用 test 合約地址
        );
        ERC1967Proxy vaultProxy = new ERC1967Proxy(address(vaultImpl), vaultInitData);
        vault = GameVault(address(vaultProxy));

        // 部署 GameLogic
        GameLogic logicImpl = new GameLogic();
        bytes memory logicInitData = abi.encodeWithSelector(
            GameLogic.initialize.selector,
            admin,
            address(vault),
            MIN_BET,
            MAX_BET
        );
        ERC1967Proxy logicProxy = new ERC1967Proxy(address(logicImpl), logicInitData);
        gameLogic = GameLogic(address(logicProxy));

        // 授予 GameLogic GAME_LOGIC_ROLE
        bytes32 GAME_LOGIC_ROLE = vault.GAME_LOGIC_ROLE();
        vm.prank(admin);
        vault.grantRole(GAME_LOGIC_ROLE, address(gameLogic));

        // 為玩家鑄造代幣並存入 Vault
        vm.startPrank(admin);
        token.mint(player1, 10000 ether);
        token.mint(player2, 10000 ether);
        vm.stopPrank();

        // 玩家存款
        vm.startPrank(player1);
        token.approve(address(vault), 5000 ether);
        vault.deposit(5000 ether);
        vm.stopPrank();

        vm.startPrank(player2);
        token.approve(address(vault), 5000 ether);
        vault.deposit(5000 ether);
        vm.stopPrank();
    }

    // ========== 初始化測試 ==========

    function testInitialization() public {
        assertEq(address(gameLogic.gameVault()), address(vault));
        assertEq(gameLogic.minBetAmount(), MIN_BET);
        assertEq(gameLogic.maxBetAmount(), MAX_BET);
        assertEq(gameLogic.totalGamesPlayed(), 0);
        assertTrue(gameLogic.hasRole(gameLogic.DEFAULT_ADMIN_ROLE(), admin));
    }

    // ========== 玩遊戲測試 ==========

    function testPlayGame() public {
        uint256 betAmount = 10 ether;
        uint256 initialBalance = vault.balanceOf(player1);

        vm.prank(player1);
        (bool won, uint256 payout) = gameLogic.playGame(betAmount);

        assertEq(gameLogic.totalGamesPlayed(), 1);
        assertEq(gameLogic.totalWagered(), betAmount);

        if (won) {
            assertEq(payout, betAmount * 2);
            assertEq(vault.balanceOf(player1), initialBalance + betAmount);
            assertEq(gameLogic.totalRewardsPaid(), payout);
        } else {
            assertEq(payout, 0);
            assertEq(vault.balanceOf(player1), initialBalance - betAmount);
            assertEq(gameLogic.totalRewardsPaid(), 0);
        }
    }

    function testPlayGameEmitsEvent() public {
        uint256 betAmount = 10 ether;

        vm.prank(player1);
        vm.expectEmit(true, true, false, false);
        emit GamePlayed(player1, 1, betAmount, false, 0);  // 只檢查固定參數
        gameLogic.playGame(betAmount);
    }

    function testCannotPlayGameWithBetTooLow() public {
        vm.prank(player1);
        vm.expectRevert("GameLogic: bet amount too low");
        gameLogic.playGame(0.5 ether);
    }

    function testCannotPlayGameWithBetTooHigh() public {
        vm.prank(player1);
        vm.expectRevert("GameLogic: bet amount too high");
        gameLogic.playGame(150 ether);
    }

    function testCannotPlayGameWithInsufficientBalance() public {
        vm.startPrank(player1);
        // 先提取大部分資金
        vault.withdraw(4900 ether);

        // 剩餘 100 ether，嘗試下注 150 ether
        vm.expectRevert("GameLogic: insufficient vault balance");
        gameLogic.playGame(150 ether);
        vm.stopPrank();
    }

    function testCannotPlayGameWhenPaused() public {
        vm.prank(admin);
        gameLogic.pause();

        vm.prank(player1);
        vm.expectRevert();
        gameLogic.playGame(10 ether);
    }

    // ========== 多局遊戲測試 ==========

    function testPlayMultipleGames() public {
        uint256 betAmount = 10 ether;
        uint256 rounds = 5;

        vm.prank(player1);
        (uint256 wins, uint256 totalPayout) = gameLogic.playMultipleGames(betAmount, rounds);

        assertEq(gameLogic.totalGamesPlayed(), rounds);
        assertEq(gameLogic.totalWagered(), betAmount * rounds);
        assertLe(wins, rounds);  // 獲勝次數不能超過總局數
        
        if (wins > 0) {
            assertEq(totalPayout, wins * betAmount * 2);
        }
    }

    function testCannotPlayMultipleGamesWithTooManyRounds() public {
        vm.prank(player1);
        vm.expectRevert("GameLogic: rounds must be between 1 and 10");
        gameLogic.playMultipleGames(10 ether, 11);
    }

    function testCannotPlayMultipleGamesWithInsufficientBalance() public {
        vm.startPrank(player1);
        vault.withdraw(4950 ether);  // 剩餘 50 ether

        vm.expectRevert("GameLogic: insufficient vault balance for multiple rounds");
        gameLogic.playMultipleGames(10 ether, 10);  // 需要 100 ether
        vm.stopPrank();
    }

    // ========== 管理功能測試 ==========

    function testSetVaultAddress() public {
        // 部署新的 Vault
        GameVault newVaultImpl = new GameVault();
        bytes memory newVaultInitData = abi.encodeWithSelector(
            GameVault.initialize.selector,
            address(token),
            admin,
            address(gameLogic)
        );
        ERC1967Proxy newVaultProxy = new ERC1967Proxy(address(newVaultImpl), newVaultInitData);

        vm.prank(admin);
        gameLogic.setVaultAddress(address(newVaultProxy));

        assertEq(address(gameLogic.gameVault()), address(newVaultProxy));
    }

    function testCannotSetVaultAddressWithoutRole() public {
        vm.prank(player1);
        vm.expectRevert();
        gameLogic.setVaultAddress(makeAddr("newVault"));
    }

    function testCannotSetVaultAddressToZero() public {
        vm.prank(admin);
        vm.expectRevert("GameLogic: vault is zero address");
        gameLogic.setVaultAddress(address(0));
    }

    function testSetBetLimits() public {
        uint256 newMinBet = 5 ether;
        uint256 newMaxBet = 500 ether;

        vm.prank(admin);
        gameLogic.setBetLimits(newMinBet, newMaxBet);

        assertEq(gameLogic.minBetAmount(), newMinBet);
        assertEq(gameLogic.maxBetAmount(), newMaxBet);
    }

    function testCannotSetBetLimitsWithInvalidValues() public {
        vm.prank(admin);
        vm.expectRevert("GameLogic: max bet must be >= min bet");
        gameLogic.setBetLimits(100 ether, 50 ether);
    }

    // ========== 查詢功能測試 ==========

    function testGetPlayerVaultBalance() public {
        uint256 balance = gameLogic.getPlayerVaultBalance(player1);
        assertEq(balance, 5000 ether);
    }

    function testGetGameStats() public {
        // 玩幾局遊戲
        vm.startPrank(player1);
        gameLogic.playGame(10 ether);
        gameLogic.playGame(20 ether);
        vm.stopPrank();

        (uint256 totalGames, uint256 totalWagered, uint256 totalRewards) = gameLogic.getGameStats();
        
        assertEq(totalGames, 2);
        assertEq(totalWagered, 30 ether);
        // totalRewards 取決於遊戲結果（隨機）
    }

    // ========== 壓力測試 ==========

    function testManyGamesInARow() public {
        vm.startPrank(player1);
        for (uint256 i = 0; i < 20; i++) {
            gameLogic.playGame(10 ether);
        }
        vm.stopPrank();

        assertEq(gameLogic.totalGamesPlayed(), 20);
        assertEq(gameLogic.totalWagered(), 200 ether);
    }

    function testMultiplePlayersSimultaneously() public {
        vm.prank(player1);
        gameLogic.playGame(10 ether);

        vm.prank(player2);
        gameLogic.playGame(20 ether);

        vm.prank(player1);
        gameLogic.playGame(15 ether);

        assertEq(gameLogic.totalGamesPlayed(), 3);
        assertEq(gameLogic.totalWagered(), 45 ether);
    }

    // ========== Fuzz 測試 ==========

    function testFuzzPlayGame(uint256 betAmount) public {
        betAmount = bound(betAmount, MIN_BET, MAX_BET);
        
        uint256 initialBalance = vault.balanceOf(player1);

        vm.prank(player1);
        (bool won, uint256 payout) = gameLogic.playGame(betAmount);

        if (won) {
            assertGe(vault.balanceOf(player1), initialBalance);
        } else {
            assertEq(vault.balanceOf(player1), initialBalance - betAmount);
        }
    }

    // ========== 版本測試 ==========

    function testVersion() public {
        assertEq(gameLogic.version(), "1.0.0");
    }
}

