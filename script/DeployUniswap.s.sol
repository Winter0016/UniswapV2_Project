// SPDX-License-Identifier: MIT

pragma solidity ^0.8.24;
import {Script} from "forge-std/Script.sol";
import {Uniswapv2} from "../src/Uniswapv2.sol";
import {DeployUniswapHelperConfig} from "./DeployUniswapHelperConfig.s.sol";
import {NetworkConfig} from "./DeployUniswapHelperConfig.s.sol";
import {IDSCEngine} from "../interfaces/IDSCEngine.sol";
import {DeployDSC} from "./DeployDSC.s.sol";

contract Deploy is Script{
    Uniswapv2 uniswapv2;
    DeployUniswapHelperConfig helperconfig;
    address[] private tokenaddresses;
    address[] private pricefeedaddresses;
    address stablecoinengine;
    address stabletoken;
    DeployDSC engine;
    function run() public{
        vm.startBroadcast();
        engine = new DeployDSC();
        (stabletoken,stablecoinengine,) = engine.run();
        helperconfig = new DeployUniswapHelperConfig();
        NetworkConfig memory config = helperconfig.returnNetwork(block.chainid);
        tokenaddresses = [config.weth,config.wbtc,stabletoken];
        pricefeedaddresses = [config.wethUsdPriceFeed,config.wbtcUsdPriceFeed,address(0)]; 
        uniswapv2 = new Uniswapv2(config.factory,config.router,tokenaddresses,pricefeedaddresses,stablecoinengine);
        bytes32 MINT_BURN_REDEEM_ROLE = keccak256("MINT_BURN_REDEEM_ROLE");
        engine.grantRoleTo(stablecoinengine, MINT_BURN_REDEEM_ROLE, address(uniswapv2));
        vm.stopBroadcast();
    }
    function testingonsepolia() public returns(address,address,address) {
        engine = new DeployDSC();
        (stabletoken,stablecoinengine,) = engine.TestonSepolia();
        helperconfig = new DeployUniswapHelperConfig();
        NetworkConfig memory config = helperconfig.returnNetwork(block.chainid);
        tokenaddresses = [config.weth,config.wbtc,stabletoken];
        pricefeedaddresses = [config.wethUsdPriceFeed,config.wbtcUsdPriceFeed,address(0)]; 

        vm.startBroadcast();

        // Deploy the Uniswapv2 contract
        uniswapv2 = new Uniswapv2(config.factory, config.router, tokenaddresses, pricefeedaddresses, stablecoinengine);

        // Role constant (must match DSCEngine role definitions)
        bytes32 MINT_BURN_REDEEM_ROLE = keccak256("MINT_BURN_REDEEM_ROLE");

        // Grant Uniswapv2 permission to mint/burn DSC
        engine.grantRoleTo(stablecoinengine, MINT_BURN_REDEEM_ROLE, address(uniswapv2));

        vm.stopBroadcast();        

        return(address(stabletoken),address(stablecoinengine),address(uniswapv2));
    }
}