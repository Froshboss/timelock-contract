// SPDX-License-Identifier: UNLICENSED
pragma solidity ^0.8.13;

import {Test} from "forge-std/Test.sol";
import {TimeLockV1} from "../src/Timelock.sol";

contract TimelockTest is Test {
    TimeLockV1 public timelock;
    address public user = address(0x123);
    address public user2 = address(0x456);

    event Deposited(address indexed user, uint vaultId, uint amount, uint unlockTime);
    event Withdrawn(address indexed user, uint vaultId, uint amount);

    function setUp() public {
        timelock = new TimeLockV1();
        timelock.initialize();
        vm.deal(user, 10 ether);
        vm.deal(user2, 10 ether);
    }

    function depositAt(address who, uint value, uint unlock) internal returns (uint) {
        vm.deal(who, value);
        vm.prank(who);
        return timelock.deposit{value: value}(unlock);
    }

    // Test basic deposit functionality
    function test_DepositCreatesVault() public {
        uint unlock = block.timestamp + 1 days;
        uint id = depositAt(user, 1 ether, unlock);
        
        (uint bal, uint ut, bool active, bool unlocked) = timelock.getVault(user, id);
        assertEq(bal, 1 ether);
        assertEq(ut, unlock);
        assertTrue(active);
        assertFalse(unlocked);
        assertEq(timelock.getVaultCount(user), 1);
    }

    function test_RevertDepositZeroValue() public {
        vm.expectRevert("Deposit must be greater than zero");
        timelock.deposit{value: 0}(block.timestamp + 10);
    }

    function test_RevertDepositPastUnlock() public {
        vm.expectRevert("Unlock time must be in the future");
        timelock.deposit{value: 1}(block.timestamp);
    }

    // Test withdraw functionality
    function test_WithdrawAfterUnlock() public {
        uint unlock = block.timestamp + 1 hours;
        uint id = depositAt(user, 1 ether, unlock);

        // Cannot withdraw before time
        vm.prank(user);
        vm.expectRevert("Funds are still locked");
        timelock.withdraw(id);

        // Warp past unlock and withdraw
        vm.warp(unlock + 1);
        vm.prank(user);
        vm.expectEmit(true, true, false, true);
        emit Withdrawn(user, id, 1 ether);
        timelock.withdraw(id);

        (, , bool active, ) = timelock.getVault(user, id);
        assertFalse(active);

        // Second withdraw reverts with inactive
        vm.prank(user);
        vm.expectRevert("Vault is not active");
        timelock.withdraw(id);
    }

    function test_RevertWithdrawInvalidId() public {
        vm.prank(user);
        vm.expectRevert("Invalid vault ID");
        timelock.withdraw(0);
    }

    // Test getter functions
    function test_GettersReflectState() public {
        uint to0 = block.timestamp;
        depositAt(user, 1 ether, to0 + 50);
        depositAt(user, 2 ether, to0 + 150);

        assertEq(timelock.getVaultCount(user), 2);
        assertEq(timelock.getTotalBalance(user), 3 ether);
    }

    // Test multiple users can use contract independently
    function test_MultipleUsers() public {
        uint unlock = block.timestamp + 1 hours;
        uint id1 = depositAt(user, 1 ether, unlock);
        uint id2 = depositAt(user2, 2 ether, unlock);

        assertEq(timelock.getVaultCount(user), 1);
        assertEq(timelock.getVaultCount(user2), 1);
        assertEq(timelock.getTotalBalance(user), 1 ether);
        assertEq(timelock.getTotalBalance(user2), 2 ether);
    }
}
