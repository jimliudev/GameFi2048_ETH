// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

import "@openzeppelin/contracts-upgradeable/token/ERC20/ERC20Upgradeable.sol";
import "@openzeppelin/contracts-upgradeable/access/AccessControlUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";
import "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";

/**
 * @title GameToken
 * @notice 可升級的 ERC-20 遊戲代幣合約
 * @dev 使用 UUPS 代理模式實現可升級性
 */
contract GameToken is 
    Initializable, 
    ERC20Upgradeable, 
    AccessControlUpgradeable, 
    UUPSUpgradeable 
{
    /// @notice 鑄幣者角色的標識符
    bytes32 public constant MINTER_ROLE = keccak256("MINTER_ROLE");
    
    /// @notice 升級者角色的標識符（用於授權合約升級）
    bytes32 public constant UPGRADER_ROLE = keccak256("UPGRADER_ROLE");

    /// @custom:oz-upgrades-unsafe-allow constructor
    constructor() {
        _disableInitializers();
    }

    /**
     * @notice 初始化代幣合約
     * @param _admin 管理員地址，將獲得 DEFAULT_ADMIN_ROLE, MINTER_ROLE 和 UPGRADER_ROLE
     */
    function initialize(address _admin) public initializer {
        require(_admin != address(0), "GameToken: admin is zero address");
        
        __ERC20_init("Game Token", "GAME");
        __AccessControl_init();
        __UUPSUpgradeable_init();

        // 授予管理員所有核心角色
        _grantRole(DEFAULT_ADMIN_ROLE, _admin);
        _grantRole(MINTER_ROLE, _admin);
        _grantRole(UPGRADER_ROLE, _admin);
    }

    /**
     * @notice 鑄造新代幣
     * @param _to 接收代幣的地址
     * @param _amount 鑄造數量
     * @dev 只有擁有 MINTER_ROLE 的地址才能調用
     */
    function mint(address _to, uint256 _amount) external onlyRole(MINTER_ROLE) {
        require(_to != address(0), "GameToken: mint to zero address");
        require(_amount > 0, "GameToken: mint amount must be greater than 0");
        _mint(_to, _amount);
    }

    /**
     * @notice 批量鑄造代幣（用於空投等場景）
     * @param _recipients 接收者地址數組
     * @param _amounts 對應的鑄造數量數組
     */
    function mintBatch(
        address[] calldata _recipients, 
        uint256[] calldata _amounts
    ) external onlyRole(MINTER_ROLE) {
        require(
            _recipients.length == _amounts.length, 
            "GameToken: recipients and amounts length mismatch"
        );
        require(_recipients.length > 0, "GameToken: empty arrays");

        for (uint256 i = 0; i < _recipients.length; i++) {
            require(_recipients[i] != address(0), "GameToken: mint to zero address");
            require(_amounts[i] > 0, "GameToken: mint amount must be greater than 0");
            _mint(_recipients[i], _amounts[i]);
        }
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

