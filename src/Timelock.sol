//SPDX-License-Identifier: MIT
pragma solidity 0.8.28;

import "@openzeppelin/contracts-upgradeable/proxy/utils/Initializable.sol";
import "@openzeppelin/contracts-upgradeable/proxy/utils/UUPSUpgradeable.sol";
import "@openzeppelin/contracts-upgradeable/access/Ownable2StepUpgradeable.sol";

contract TimeLockV1 is Initializable, UUPSUpgradeable, Ownable2StepUpgradeable {
    
    struct Vault {
        uint balance;
        uint unlockTime;
        bool active;
    }
    
    mapping(address => Vault[]) private vaults;

    event Deposited(address indexed user, uint vaultId, uint amount, uint unlockTime);
    event Withdrawn(address indexed user, uint vaultId, uint amount);

    function initialize() public initializer {
        __Ownable2Step_init();
    }

    function deposit(uint _unlockTime) external payable returns (uint) {
        require(msg.value > 0, "Deposit must be greater than zero");
        require(_unlockTime > block.timestamp, "Unlock time must be in the future");

        vaults[msg.sender].push(Vault({
            balance: msg.value,
            unlockTime: _unlockTime,
            active: true
        }));

        uint vaultId = vaults[msg.sender].length - 1;
        emit Deposited(msg.sender, vaultId, msg.value, _unlockTime);
        return vaultId;
    }

    function withdraw(uint _vaultId) external {
        require(_vaultId < vaults[msg.sender].length, "Invalid vault ID");
        
        Vault storage userVault = vaults[msg.sender][_vaultId];
        require(userVault.active, "Vault is not active");
        require(userVault.balance > 0, "Vault has zero balance");
        require(block.timestamp >= userVault.unlockTime, "Funds are still locked");

        uint amount = userVault.balance;
        userVault.balance = 0;
        userVault.active = false;

        (bool success, ) = payable(msg.sender).call{value: amount}("");
        require(success, "Transfer failed");
        
        emit Withdrawn(msg.sender, _vaultId, amount);
    }

    function getVault(address _user, uint _vaultId) external view returns (
        uint balance, uint unlockTime, bool active, bool isUnlocked
    ) {
        require(_vaultId < vaults[_user].length, "Invalid vault ID");
        Vault storage vault = vaults[_user][_vaultId];
        return (
            vault.balance,
            vault.unlockTime,
            vault.active,
            block.timestamp >= vault.unlockTime
        );
    }

    function getVaultCount(address _user) external view returns (uint) {
        return vaults[_user].length;
    }

    function getTotalBalance(address _user) external view returns (uint total) {
        Vault[] storage userVaults = vaults[_user];
        for (uint i = 0; i < userVaults.length; i++) {
            if (userVaults[i].active) {
                total += userVaults[i].balance;
            }
        }
        return total;
    }

    function _authorizeUpgrade(address newImplementation) internal override onlyOwner {}
}
