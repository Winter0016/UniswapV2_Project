// SPDX-License-Identifier: MIT

pragma solidity ^0.8.18;
import {Script} from "forge-std/Script.sol";

import {DecentralizedStableCoin} from "../src/DecentralizedStablecoin.sol";
import {DSCEngine} from "../src/DSCEngine.sol";
import {HelperConfig} from "./DeployDSCHelperconfig.s.sol";


contract DeployDSC is Script{
    address[] public tokenAddresses;
    address[] public priceFeedAddresses;
    HelperConfig config = new HelperConfig();


    function run()external returns(address,address,address){

        (address wethUsdPriceFeed,address wbtcUsdPriceFeed,address weth,address wbtc,uint256 deployerKey) = config.activeNetworkConfig();

        tokenAddresses = [weth,wbtc];
        priceFeedAddresses = [wethUsdPriceFeed,wbtcUsdPriceFeed];

        if(block.chainid == 11155111){
            // vm.startBroadcast();
            DecentralizedStableCoin dsc = new DecentralizedStableCoin();
            DSCEngine engine = new DSCEngine(tokenAddresses,priceFeedAddresses,address(dsc));
            dsc.transferOwnership((address(engine)));
            // vm.stopBroadcast();
            return (address(dsc),address(engine),address(config));
        }else{
            // vm.startBroadcast(deployerKey);
            DecentralizedStableCoin dsc = new DecentralizedStableCoin();
            DSCEngine engine = new DSCEngine(tokenAddresses,priceFeedAddresses,address(dsc));
            dsc.transferOwnership((address(engine)));
            // vm.stopBroadcast();
            return (address(dsc),address(engine),address(config));
        }
    }
    function TestonSepolia() external returns(address,address,address){
        (address wethUsdPriceFeed,address wbtcUsdPriceFeed,address weth,address wbtc,uint256 deployerKey) = config.activeNetworkConfig();

        tokenAddresses = [weth,wbtc];
        priceFeedAddresses = [wethUsdPriceFeed,wbtcUsdPriceFeed];
        
        DecentralizedStableCoin dsc = new DecentralizedStableCoin();
        DSCEngine engine = new DSCEngine(tokenAddresses,priceFeedAddresses,address(dsc));
        dsc.transferOwnership((address(engine)));
        return (address(dsc),address(engine),address(config));
    }
    // helper so Deploy.s.sol can use DeployDSC’s admin rights to grant roles
    function grantRoleTo(address engineAddr, bytes32 role, address grantee) external {
        DSCEngine(engineAddr).grantRole(role, grantee);
    }
}