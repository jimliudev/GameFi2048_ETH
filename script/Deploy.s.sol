// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "forge-std/Script.sol";
import "../contracts/GameToken.sol";
import "../contracts/GameVault.sol";
import "../contracts/GameLogic.sol";
import "@openzeppelin/contracts/proxy/ERC1967/ERC1967Proxy.sol";

/**
 * @title DeployScript
 * @notice Foundry 部署腳本 - 部署完整的 GameFi 系統
 * 
 * 使用方法：
 * 1. 設置環境變數（.env 文件）
 * 2. 執行部署：
 *    forge script script/Deploy.s.sol:DeployScript --rpc-url $SEPOLIA_RPC_URL --broadcast --verify -vvvv
 * 
 * 驗證合約：
 *    forge verify-contract <PROXY_ADDRESS> ERC1967Proxy --chain sepolia --watch
 */
contract DeployScript is Script {
    // 從環境變數讀取配置
    address public admin;
    uint256 public minBetAmount;
    uint256 public maxBetAmount;

    // 部署的合約地址
    GameToken public gameToken;
    GameVault public gameVault;
    GameLogic public gameLogic;

    address public gameTokenProxy;
    address public gameVaultProxy;
    address public gameLogicProxy;

    function setUp() public {
        // 讀取環境變數
        admin = vm.envOr("ADMIN_ADDRESS", msg.sender);
        minBetAmount = vm.envOr("MIN_BET_AMOUNT", uint256(1 ether));
        maxBetAmount = vm.envOr("MAX_BET_AMOUNT", uint256(100 ether));
    }

    function run() public {
        // 開始廣播交易
        uint256 deployerPrivateKey = vm.envUint("PRIVATE_KEY");
        address deployer = vm.addr(deployerPrivateKey);
        
        console.log("========================================");
        console.log("Deployer:", deployer);
        console.log("Admin:", admin);
        console.log("Min Bet:", minBetAmount);
        console.log("Max Bet:", maxBetAmount);
        console.log("========================================");

        vm.startBroadcast(deployerPrivateKey);

        // ====================================
        // 步驟 1: 部署 GameToken
        // ====================================
        console.log("\n[1/6] Deploying GameToken implementation...");
        GameToken gameTokenImpl = new GameToken();
        console.log("GameToken implementation:", address(gameTokenImpl));

        console.log("[2/6] Deploying GameToken proxy...");
        bytes memory gameTokenInitData = abi.encodeWithSelector(
            GameToken.initialize.selector,
            admin
        );
        ERC1967Proxy gameTokenProxyContract = new ERC1967Proxy(
            address(gameTokenImpl),
            gameTokenInitData
        );
        gameTokenProxy = address(gameTokenProxyContract);
        gameToken = GameToken(gameTokenProxy);
        console.log("GameToken proxy:", gameTokenProxy);

        // ====================================
        // 步驟 2: 部署 GameVault（使用臨時地址）
        // ====================================
        console.log("\n[3/6] Deploying GameVault implementation...");
        GameVault gameVaultImpl = new GameVault();
        console.log("GameVault implementation:", address(gameVaultImpl));

        console.log("[4/6] Deploying GameVault proxy...");
        bytes memory gameVaultInitData = abi.encodeWithSelector(
            GameVault.initialize.selector,
            address(gameToken),
            admin,
            deployer  // 臨時使用 deployer 地址，稍後授予 GameLogic
        );
        ERC1967Proxy gameVaultProxyContract = new ERC1967Proxy(
            address(gameVaultImpl),
            gameVaultInitData
        );
        gameVaultProxy = address(gameVaultProxyContract);
        gameVault = GameVault(gameVaultProxy);
        console.log("GameVault proxy:", gameVaultProxy);

        // ====================================
        // 步驟 3: 部署 GameLogic
        // ====================================
        console.log("\n[5/6] Deploying GameLogic implementation...");
        GameLogic gameLogicImpl = new GameLogic();
        console.log("GameLogic implementation:", address(gameLogicImpl));

        console.log("[6/6] Deploying GameLogic proxy...");
        bytes memory gameLogicInitData = abi.encodeWithSelector(
            GameLogic.initialize.selector,
            admin,
            gameVaultProxy,
            minBetAmount,
            maxBetAmount
        );
        ERC1967Proxy gameLogicProxyContract = new ERC1967Proxy(
            address(gameLogicImpl),
            gameLogicInitData
        );
        gameLogicProxy = address(gameLogicProxyContract);
        gameLogic = GameLogic(gameLogicProxy);
        console.log("GameLogic proxy:", gameLogicProxy);

        // ====================================
        // 步驟 4: 配置權限
        // ====================================
        console.log("\n========================================");
        console.log("Configuring roles and permissions...");
        console.log("========================================");

        // 授予 GameLogic GAME_LOGIC_ROLE
        bytes32 GAME_LOGIC_ROLE = gameVault.GAME_LOGIC_ROLE();
        gameVault.grantRole(GAME_LOGIC_ROLE, gameLogicProxy);
        console.log("Granted GAME_LOGIC_ROLE to GameLogic");

        // 撤銷 deployer 的臨時 GAME_LOGIC_ROLE
        if (gameVault.hasRole(GAME_LOGIC_ROLE, deployer)) {
            gameVault.revokeRole(GAME_LOGIC_ROLE, deployer);
            console.log("Revoked temporary GAME_LOGIC_ROLE from deployer");
        }

        vm.stopBroadcast();

        // ====================================
        // 部署總結
        // ====================================
        console.log("\n========================================");
        console.log("DEPLOYMENT SUMMARY");
        console.log("========================================");
        console.log("GameToken Proxy:", gameTokenProxy);
        console.log("GameVault Proxy:", gameVaultProxy);
        console.log("GameLogic Proxy:", gameLogicProxy);
        console.log("========================================");
        console.log("\nVerify contracts with:");
        console.log("forge verify-contract", gameTokenProxy, "contracts/GameToken.sol:GameToken --chain-id <CHAIN_ID> --watch");
        console.log("========================================");

        // 將地址保存到文件（可選）
        _saveDeployment();
    }

    function _saveDeployment() internal {
        string memory deploymentData = string(
            abi.encodePacked(
                "GameToken Proxy: ", vm.toString(gameTokenProxy), "\n",
                "GameVault Proxy: ", vm.toString(gameVaultProxy), "\n",
                "GameLogic Proxy: ", vm.toString(gameLogicProxy), "\n"
            )
        );
        
        string memory filename = string(
            abi.encodePacked("deployments/", vm.toString(block.chainid), ".txt")
        );
        
        vm.writeFile(filename, deploymentData);
        console.log("\nDeployment addresses saved to:", filename);
    }
}

