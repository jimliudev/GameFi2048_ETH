// SPDX-License-Identifier: MIT
pragma solidity ^0.8.20;

/**
 * @title IGameVault
 * @notice 遊戲資金庫接口，供遊戲邏輯合約調用
 */
interface IGameVault {
    /**
     * @notice 從用戶的內部餘額中扣除金額（遊戲消費）
     * @param _user 用戶地址
     * @param _amount 扣除金額
     */
    function spend(address _user, uint256 _amount) external;

    /**
     * @notice 向用戶的內部餘額增加金額（遊戲獎勵）
     * @param _user 用戶地址
     * @param _amount 增加金額
     */
    function credit(address _user, uint256 _amount) external;

    /**
     * @notice 查詢用戶的內部餘額
     * @param _user 用戶地址
     * @return 用戶餘額
     */
    function balanceOf(address _user) external view returns (uint256);
}

