// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Test.sol";
import "../contracts/GameToken.sol";
import "../contracts/GameVault.sol";
import "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";

/**
 * @title GameVaultTest
 * @notice GameVault 合約的單元測試
 * 
 * 運行測試：
 *   forge test --match-contract GameVaultTest -vv
 */
contract GameVaultTest is Test {
    GameToken public token;
    GameVault public vault;
    
    address public admin;
    address public gameLogic;
    address public player1;
    address public player2;

    bytes32 public constant GAME_LOGIC_ROLE = keccak256("GAME_LOGIC_ROLE");
    bytes32 public constant PAUSER_ROLE = keccak256("PAUSER_ROLE");

    event Deposited(address indexed user, uint256 amount, uint256 newBalance);
    event Withdrawn(address indexed user, uint256 amount, uint256 newBalance);
    event Spent(address indexed user, uint256 amount, uint256 newBalance);
    event Credited(address indexed user, uint256 amount, uint256 newBalance);

    function setUp() public {
        admin = makeAddr("admin");
        gameLogic = makeAddr("gameLogic");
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

        // 部署 GameVault
        GameVault vaultImpl = new GameVault();
        bytes memory vaultInitData = abi.encodeWithSelector(
            GameVault.initialize.selector,
            address(token),
            admin,
            gameLogic
        );
        ERC1967Proxy vaultProxy = new ERC1967Proxy(address(vaultImpl), vaultInitData);
        vault = GameVault(address(vaultProxy));

        // 為玩家鑄造代幣
        vm.startPrank(admin);
        token.mint(player1, 10000 ether);
        token.mint(player2, 10000 ether);
        vm.stopPrank();
    }

    // ========== 初始化測試 ==========

    function testInitialization() public {
        assertEq(address(vault.gameToken()), address(token));
        assertTrue(vault.hasRole(vault.DEFAULT_ADMIN_ROLE(), admin));
        assertTrue(vault.hasRole(GAME_LOGIC_ROLE, gameLogic));
        assertTrue(vault.hasRole(PAUSER_ROLE, admin));
    }

    // ========== Deposit 測試 ==========

    function testDeposit() public {
        uint256 depositAmount = 1000 ether;

        vm.startPrank(player1);
        token.approve(address(vault), depositAmount);
        
        vm.expectEmit(true, false, false, true);
        emit Deposited(player1, depositAmount, depositAmount);
        vault.deposit(depositAmount);
        vm.stopPrank();

        assertEq(vault.balanceOf(player1), depositAmount);
        assertEq(token.balanceOf(address(vault)), depositAmount);
    }

    function testDepositMultipleTimes() public {
        vm.startPrank(player1);
        token.approve(address(vault), 5000 ether);
        
        vault.deposit(1000 ether);
        vault.deposit(2000 ether);
        vault.deposit(1500 ether);
        vm.stopPrank();

        assertEq(vault.balanceOf(player1), 4500 ether);
    }

    function testCannotDepositZeroAmount() public {
        vm.prank(player1);
        vm.expectRevert("GameVault: deposit amount must be greater than 0");
        vault.deposit(0);
    }

    function testCannotDepositWithoutApproval() public {
        vm.prank(player1);
        vm.expectRevert();
        vault.deposit(1000 ether);
    }

    function testCannotDepositWhenPaused() public {
        vm.prank(admin);
        vault.pause();

        vm.startPrank(player1);
        token.approve(address(vault), 1000 ether);
        vm.expectRevert();
        vault.deposit(1000 ether);
        vm.stopPrank();
    }

    // ========== Withdraw 測試 ==========

    function testWithdraw() public {
        // 先存款
        vm.startPrank(player1);
        token.approve(address(vault), 1000 ether);
        vault.deposit(1000 ether);

        uint256 playerBalanceBefore = token.balanceOf(player1);

        // 提款
        vm.expectEmit(true, false, false, true);
        emit Withdrawn(player1, 500 ether, 500 ether);
        vault.withdraw(500 ether);
        vm.stopPrank();

        assertEq(vault.balanceOf(player1), 500 ether);
        assertEq(token.balanceOf(player1), playerBalanceBefore + 500 ether);
    }

    function testWithdrawAll() public {
        vm.startPrank(player1);
        token.approve(address(vault), 1000 ether);
        vault.deposit(1000 ether);
        
        vault.withdraw(1000 ether);
        vm.stopPrank();

        assertEq(vault.balanceOf(player1), 0);
    }

    function testCannotWithdrawMoreThanBalance() public {
        vm.startPrank(player1);
        token.approve(address(vault), 1000 ether);
        vault.deposit(1000 ether);

        vm.expectRevert("GameVault: insufficient balance");
        vault.withdraw(1500 ether);
        vm.stopPrank();
    }

    function testCannotWithdrawZeroAmount() public {
        vm.prank(player1);
        vm.expectRevert("GameVault: withdraw amount must be greater than 0");
        vault.withdraw(0);
    }

    function testCannotWithdrawWhenPaused() public {
        vm.startPrank(player1);
        token.approve(address(vault), 1000 ether);
        vault.deposit(1000 ether);
        vm.stopPrank();

        vm.prank(admin);
        vault.pause();

        vm.prank(player1);
        vm.expectRevert();
        vault.withdraw(500 ether);
    }

    // ========== Spend 測試 (遊戲邏輯調用) ==========

    function testSpend() public {
        // 玩家存款
        vm.startPrank(player1);
        token.approve(address(vault), 1000 ether);
        vault.deposit(1000 ether);
        vm.stopPrank();

        // 遊戲邏輯扣款
        vm.prank(gameLogic);
        vm.expectEmit(true, false, false, true);
        emit Spent(player1, 300 ether, 700 ether);
        vault.spend(player1, 300 ether);

        assertEq(vault.balanceOf(player1), 700 ether);
    }

    function testCannotSpendWithoutRole() public {
        vm.startPrank(player1);
        token.approve(address(vault), 1000 ether);
        vault.deposit(1000 ether);
        vm.stopPrank();

        vm.prank(player2);
        vm.expectRevert();
        vault.spend(player1, 300 ether);
    }

    function testCannotSpendMoreThanBalance() public {
        vm.startPrank(player1);
        token.approve(address(vault), 500 ether);
        vault.deposit(500 ether);
        vm.stopPrank();

        vm.prank(gameLogic);
        vm.expectRevert("GameVault: insufficient balance");
        vault.spend(player1, 1000 ether);
    }

    // ========== Credit 測試 (遊戲邏輯調用) ==========

    function testCredit() public {
        // 玩家存款
        vm.startPrank(player1);
        token.approve(address(vault), 1000 ether);
        vault.deposit(1000 ether);
        vm.stopPrank();

        // 遊戲發放獎勵
        vm.prank(gameLogic);
        vm.expectEmit(true, false, false, true);
        emit Credited(player1, 500 ether, 1500 ether);
        vault.credit(player1, 500 ether);

        assertEq(vault.balanceOf(player1), 1500 ether);
    }

    function testCannotCreditWithoutRole() public {
        vm.prank(player2);
        vm.expectRevert();
        vault.credit(player1, 500 ether);
    }

    // ========== 暫停機制測試 ==========

    function testPauseAndUnpause() public {
        vm.prank(admin);
        vault.pause();
        assertTrue(vault.paused());

        vm.prank(admin);
        vault.unpause();
        assertFalse(vault.paused());
    }

    function testCannotPauseWithoutRole() public {
        vm.prank(player1);
        vm.expectRevert();
        vault.pause();
    }

    // ========== 完整遊戲流程測試 ==========

    function testFullGameFlow() public {
        // 1. 玩家存款
        vm.startPrank(player1);
        token.approve(address(vault), 1000 ether);
        vault.deposit(1000 ether);
        vm.stopPrank();

        assertEq(vault.balanceOf(player1), 1000 ether);

        // 2. 遊戲扣除賭注
        vm.prank(gameLogic);
        vault.spend(player1, 100 ether);
        assertEq(vault.balanceOf(player1), 900 ether);

        // 3. 玩家獲勝，獲得獎勵
        vm.prank(gameLogic);
        vault.credit(player1, 200 ether);
        assertEq(vault.balanceOf(player1), 1100 ether);

        // 4. 玩家提取獎金
        vm.prank(player1);
        vault.withdraw(1100 ether);
        assertEq(vault.balanceOf(player1), 0);
    }

    // ========== Fuzz 測試 ==========

    function testFuzzDeposit(uint256 amount) public {
        amount = bound(amount, 1, 10000 ether);

        vm.startPrank(player1);
        token.approve(address(vault), amount);
        vault.deposit(amount);
        vm.stopPrank();

        assertEq(vault.balanceOf(player1), amount);
    }

    function testFuzzDepositAndWithdraw(uint256 depositAmount, uint256 withdrawAmount) public {
        depositAmount = bound(depositAmount, 1, 10000 ether);
        withdrawAmount = bound(withdrawAmount, 1, depositAmount);

        vm.startPrank(player1);
        token.approve(address(vault), depositAmount);
        vault.deposit(depositAmount);
        vault.withdraw(withdrawAmount);
        vm.stopPrank();

        assertEq(vault.balanceOf(player1), depositAmount - withdrawAmount);
    }

    // ========== 版本測試 ==========

    function testVersion() public {
        assertEq(vault.version(), "1.0.0");
    }
}

