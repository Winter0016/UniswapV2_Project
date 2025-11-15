// SPDX-License-Identifier: MIT

pragma solidity ^0.8.18;
import {AggregatorV3Interface} from "chainlink-brownie-contracts/contracts/src/v0.8/shared/interfaces/AggregatorV3Interface.sol";
/*
@title OracleLib
@author Patrick Collins
@notice This library is used to check the ChainLink Oracle for stale data.
If a price is stale, the function revert and render the DSCEngine unusable - this is by desgined 
We want the DSCEngine to freeze if prices become stale.
So if the ChainLink network explodes and you have a lot of money locked in the protocol...
*/

library OracleLib {
    error OracleLib_StalePrice();
    uint256 private constant TIMEOUT = 3 hours; // 3 * 60 * 60 = 10800 seconds
    function staleCheckLatestRound(AggregatorV3Interface priceFeed) public view returns(uint80,int256,uint256,uint256,uint80){
        (uint80 roundId,
        int256 answer,
        uint256 startedAt,
        uint256 updatedAt,
        uint80 answeredInRound)= priceFeed.latestRoundData();
        
        uint256 secondsSince = block.timestamp - updatedAt;
        if(secondsSince > TIMEOUT) revert OracleLib_StalePrice();
        return(roundId,answer,startedAt,updatedAt,answeredInRound);
    }
}