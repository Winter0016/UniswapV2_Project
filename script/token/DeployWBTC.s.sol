//SPDX-License-Identifier: MIT

pragma solidity ^0.8.24;
import {Script} from "forge-std/Script.sol";
import {WBTC} from "../../src/token/WBTC.sol";

contract DeployWBTC is Script{
    bytes32 public constant MINTER_ROLE = keccak256("MINTER_ROLE");
    bytes32 public constant DEFAULT_ADMIN_ROLE = 0x00;
    address admin = 0x57099326F00d72E00dc4416FF638136853E5330e;
    WBTC wbtc;
    function run() public returns(address){
        vm.startBroadcast();
        wbtc = new WBTC();
        wbtc.grantRole(DEFAULT_ADMIN_ROLE, admin);
        // wbtc.grantRole(MINTER_ROLE, admin);
        // wbtc.revokeRole(DEFAULT_ADMIN_ROLE, address(this));
        vm.stopBroadcast();
        return address(wbtc);
    }
    function testOnSepolia() public returns(address){
        vm.startBroadcast();
        wbtc = new WBTC();
        vm.stopBroadcast();
        return address(wbtc);
    }
    function grantRoleToSomeone(address someone) external{
        vm.startBroadcast();
        wbtc.grantRole(MINTER_ROLE, someone);
        vm.stopBroadcast();
    }
    function revokeroleAndGrantNewAdmin(address someone) public{
        vm.startBroadcast();
        wbtc.grantRole(DEFAULT_ADMIN_ROLE, someone);
        wbtc.grantRole(MINTER_ROLE, someone);
        wbtc.revokeRole(DEFAULT_ADMIN_ROLE, address(this));
        vm.stopBroadcast();
    }
    
}