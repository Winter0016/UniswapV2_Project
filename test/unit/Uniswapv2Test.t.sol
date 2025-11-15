// SPDX-License-Identifier: MIT

pragma solidity ^0.8.24;

import {Test,console} from "forge-std/Test.sol";
import {Deploy} from "../../script/DeployUniswap.s.sol";
import {Uniswapv2} from "../../src/Uniswapv2.sol";
import {IDSCEngine} from "../../interfaces/IDSCEngine.sol";
import {DSCEngine} from "../../src/DSCEngine.sol";
import {IERC20} from "openzeppelin-contracts/contracts/token/ERC20/IERC20.sol";
import {IUniswapV2Router01} from "v2-periphery/interfaces/IUniswapV2Router01.sol";
import {IUniswapV2Factory} from "v2-core/interfaces/IUniswapV2Factory.sol";
import {IUniswapV2Pair} from "v2-core/interfaces/IUniswapV2Pair.sol";
import {DeployWBTC} from "../../script/token/DeployWBTC.s.sol";
import {WBTC} from "../../src/token/WBTC.sol";

interface ITOKEN {
    function deposit() external payable;
    function withdraw(uint256 wad) external;
    function mint(address to,uint256 amount) external;
}
contract Uniswapv2Test is Test {
    bytes32 public constant DEFAULT_ADMIN_ROLE = 0x00;

    WBTC wbtcContract;
    Deploy deployed;
    DSCEngine engine;
    Uniswapv2 uniswapv2ThirdParty;
    DeployWBTC deploywbtc;
    address tokenstablecoin;
    address stablecoinengine;
    address uniswapv2;
    address Alice;
    address Ryan;
    uint256 RyanPk;
    address weth = 0xdd13E55209Fd76AfE204dBda4007C227904f0a81;
    address wbtc;

    address tokenbtc = 0x60A486702b52CdDDa161350Ec7148CD029F2BC8A; 


    function setUp() public {
        deployed = new Deploy();
        deploywbtc = new DeployWBTC();
        wbtc = deploywbtc.testOnSepolia();
        wbtcContract = WBTC(wbtc);
        (tokenstablecoin,stablecoinengine,uniswapv2) = deployed.testingonsepolia();
        engine = DSCEngine(stablecoinengine);
        uniswapv2ThirdParty = Uniswapv2(uniswapv2);
        (Ryan, RyanPk) = makeAddrAndKey("Ryan");
        vm.deal(Ryan,100 ether);

        Alice = makeAddr("Alice");
        vm.deal(Alice,100 ether);
        deploywbtc.grantRoleToSomeone(address(Alice));
    }
    modifier AliceMintWeth(){
        vm.prank(Alice);
        ITOKEN(weth).deposit{value: 20 ether}(); 
        _;
    }
    modifier AliceDepositWethAndMintStableCoin(){
        vm.startPrank(Alice);
        uint256 SafeAmountToMint = engine.getValidSafeAmountMintCoinFromCollateral(address(weth), 10 ether);
        console.log("SafeAmountToMint: ",SafeAmountToMint);
        IERC20(weth).approve(address(engine), 10 ether);
        engine.depositCollateralAndMintDsc(address(weth),10 ether,SafeAmountToMint);
        (uint256 totaldscminted, uint256 collateralvalueinusd) = engine.getAccountInformation(address(Alice));
        vm.stopPrank();
        assertEq(totaldscminted, SafeAmountToMint);
        console.log("collateral value in usd: ",collateralvalueinusd);
        _;
    }
    modifier RyanDepositWeth(){
        vm.prank(Ryan);
        ITOKEN(weth).deposit{value: 20 ether}(); 
        _;
    }
    modifier RyanDepositWethAndMintStableCoin () {
        vm.startPrank(Ryan);
        uint256 SafeAmountToMint = engine.getValidSafeAmountMintCoinFromCollateral(address(weth), 10 ether);
        IERC20(weth).approve(address(engine), 10 ether);
        engine.depositCollateralAndMintDsc(address(weth),10 ether,SafeAmountToMint);
        (uint256 totaldscminted, uint256 collateralvalueinusd) = engine.getAccountInformation(address(Ryan));
        vm.stopPrank();
        assertEq(totaldscminted, SafeAmountToMint);
        console.log("Ryan collateral value in usd: ",collateralvalueinusd);
        console.log("Ryan totaldscminted: ",totaldscminted);
        _;
    }
    function testUniswapv2HasMintBurnRedeemRole() public {
        // Role to check
        bytes32 MINT_BURN_REDEEM_ROLE = keccak256("MINT_BURN_REDEEM_ROLE");

        // Check if Uniswapv2 has the role in DSCEngine
        bool hasRole = engine.hasRole(MINT_BURN_REDEEM_ROLE, address(uniswapv2ThirdParty));

        console.log("Does Uniswapv2 have MINT_BURN_REDEEM_ROLE?", hasRole);
        assertTrue(hasRole, "Uniswapv2 does NOT have the MINT_BURN_REDEEM_ROLE!");
    }

    function testCheckingAliceStableTokenBalance() AliceMintWeth AliceDepositWethAndMintStableCoin public {
        uint256 balancecollateral = engine.getCollateralBalanceOfUser(address(Alice), weth);
        uint256 balanceStablecoin = IERC20(tokenstablecoin).balanceOf(address(Alice));
        console.log("collateral balance: ",balancecollateral);
        console.log("stable coin balance: ",balanceStablecoin);
    }
    function testCheckingAliceStableCoinBalanceAfterManuallyDepositAndMint() AliceMintWeth public{
        vm.startPrank(Alice);
        IERC20(weth).approve(address(engine), 10 ether);
        engine.depositCollateral(weth, 10 ether);
        engine.mintDsc(20);
        uint256 balancecollateral = engine.getCollateralBalanceOfUser(address(Alice), weth);
        uint256 balanceStablecoin = IERC20(tokenstablecoin).balanceOf(address(Alice));
        console.log("collateral balance: ",balancecollateral);
        console.log("stable coin balance: ",balanceStablecoin);
        vm.stopPrank();
    }

    function testCanCallContractOnSepolia() AliceMintWeth public{
        uint256 alicebalance1 = IERC20(weth).balanceOf(Alice);
        assertEq(alicebalance1,20 ether);
        vm.prank(Alice);
        IERC20(weth).transfer(Ryan,5 ether);
        uint256 alicebalance2 = IERC20(weth).balanceOf(Alice);
        uint256 ryanbalance = IERC20(weth).balanceOf(Ryan);
    }
    function testAliceCanCreatePairAndAddLiquidity () AliceMintWeth AliceDepositWethAndMintStableCoin public returns(address,uint256,uint256) {
        console.log("All modifer passed!");
        (address factory, address router) = uniswapv2ThirdParty.returnFactoryAndRouterAddresses();
        vm.startPrank(Alice);
        (uint256 totaldscminted, uint256 collateralvalueinusd) = engine.getAccountInformation(address(Alice));
        IERC20(weth).approve(address(uniswapv2ThirdParty), 10 ether);
        // IERC20(tokenstablecoin).approve(address(uniswapv2ThirdParty),totaldscminted); //already added exclusive_transfering
        uint256 LP_token = uniswapv2ThirdParty.addLiquidity(weth, tokenstablecoin, 10 ether, totaldscminted, 1 ether, 1 ether);
        // IERC20(weth).approve(router,10 ether);
        // IERC20(tokenstablecoin).approve(router,totaldscminted);
        // (, ,uint LP_token) = IUniswapV2Router01(router).addLiquidity(weth, tokenstablecoin, 10 ether, totaldscminted, 1 ether, 1 ether, address(Alice), block.timestamp); //This will cost as much fee as above.
        address pair = IUniswapV2Factory(factory).getPair(weth, tokenstablecoin);
        assert(pair != address(0));
        uint256 balance_lp_alice = IUniswapV2Pair(pair).balanceOf(address(Alice));
        assertEq(balance_lp_alice, LP_token);
        vm.stopPrank();
        console.log("Alice tokenA balance before remove liquidity : ",IERC20(weth).balanceOf(address(Alice)));
        console.log("Alice tokenB balance before remove liquidity : ",IERC20(tokenstablecoin).balanceOf(address(Alice)));
        return (pair,balance_lp_alice,totaldscminted);
    }
    function testUserCanRemoveLiquidity() public{
        (address factory, address router) = uniswapv2ThirdParty.returnFactoryAndRouterAddresses();
        (address pair,uint256 balance_lp_alice,uint256 totaldscminted) = testAliceCanCreatePairAndAddLiquidity();
        vm.startPrank(Alice);
        IERC20(pair).approve(address(uniswapv2ThirdParty), balance_lp_alice);
        (uint256 tokenA_afterRemoveLiquidity,uint256 tokenB_afterRemoveLiquidity) = uniswapv2ThirdParty.removeLiquidity(address(weth), tokenstablecoin, balance_lp_alice, 1 ether, 1 ether);
        // IERC20(pair).approve(router,balance_lp_alice);
        // (uint256 tokenA_afterRemoveLiquidity,uint256 tokenB_afterRemoveLiquidity) = IUniswapV2Router01(router).removeLiquidity(address(weth), tokenstablecoin, balance_lp_alice, 1 ether, 1 ether,address(Alice), block.timestamp); //This will cost as much fee as above.
        vm.stopPrank();
        console.log("Alice tokenA balance after remove liquidity : ",IERC20(weth).balanceOf(address(Alice)));
        console.log("Alice tokenB balance after remove liquidity : ",IERC20(tokenstablecoin).balanceOf(address(Alice)));
        assertEq(IERC20(weth).balanceOf(address(Alice)), tokenA_afterRemoveLiquidity);
        assertEq(IERC20(tokenstablecoin).balanceOf(address(Alice)),tokenB_afterRemoveLiquidity);
        /////////
        // assertEq(tokenA_afterRemoveLiquidity, 10 ether);
        // assertEq(tokenB_afterRemoveLiquidity, totaldscminted); 
        // Alice is the first liquidity provider, so she cannot withdraw 100% of her deposited tokens.
        // This is because the first LP minted includes MINIMUM_LIQUIDITY (e.g., 1000 LP) which is burned to address(0)
        // to prevent the pool from being drained. These LPs remain locked, so the withdrawn amounts will be slightly less than deposited.

    }
    function testRyanCanRemoveLiquidityAndReceiveTheSameAmountHePutInAsTheSecondAdder() public RyanDepositWeth() RyanDepositWethAndMintStableCoin(){
        (address pair, ,) = testAliceCanCreatePairAndAddLiquidity();
        (address factory, address router) = uniswapv2ThirdParty.returnFactoryAndRouterAddresses();
        vm.startPrank(Ryan);
        (uint256 totaldscminted, uint256 collateralvalueinusd) = engine.getAccountInformation(address(Ryan));
        IERC20(weth).approve(address(uniswapv2ThirdParty), 10 ether);
        // IERC20(tokenstablecoin).approve(address(uniswapv2ThirdParty),totaldscminted);
        uint256 LP_token = uniswapv2ThirdParty.addLiquidity(weth, tokenstablecoin, 10 ether, totaldscminted, 1 ether, 1 ether);

        uint256 balance_lp_Ryan = IUniswapV2Pair(pair).balanceOf(address(Ryan));
        assertEq(balance_lp_Ryan, LP_token);

        IERC20(pair).approve(address(uniswapv2ThirdParty), balance_lp_Ryan);
        (uint256 tokenA_afterRemoveLiquidity,uint256 tokenB_afterRemoveLiquidity) = uniswapv2ThirdParty.removeLiquidity(address(weth), tokenstablecoin, balance_lp_Ryan, 1 ether, 1 ether);
        assertEq(IERC20(weth).balanceOf(address(Ryan)), tokenA_afterRemoveLiquidity);
        assertEq(IERC20(tokenstablecoin).balanceOf(address(Ryan)),tokenB_afterRemoveLiquidity);
        assertEq(tokenA_afterRemoveLiquidity, 10 ether,"weth shit");
        assertEq(tokenB_afterRemoveLiquidity, totaldscminted,"coin shit"); 
        vm.stopPrank();
    }
    function testZapAddLiquidityWithWeth() RyanDepositWeth public returns(address){
        (address pair,uint256 balance_lp_alice,uint256 totaldscminted) = testAliceCanCreatePairAndAddLiquidity();
        vm.startPrank(Ryan);

        IERC20(weth).approve(address(uniswapv2ThirdParty), 10 ether);
        // IERC20(tokenstablecoin).approve(address(uniswapv2ThirdParty), type(uint256).max); // already added the exclusive_approving and transfering
        (uint liquidity,uint256 AmountEthToAddLiquidate,uint256 AmountEthToDepositToMintStableCoin,uint256 AmountStableCoinToAddLiquidate) = uniswapv2ThirdParty.zapAddLiquidity(weth, tokenstablecoin, weth, 10 ether, 1 ether, 1 ether);
        vm.stopPrank();
        assertGt(IERC20(pair).balanceOf(address(Ryan)),0 , "Ryan receives no LP token");
        uint256 leftoverweth = IERC20(weth).balanceOf(address(uniswapv2ThirdParty));
        uint256 leftovercoin = IERC20(tokenstablecoin).balanceOf(address(uniswapv2ThirdParty));
        console.log("leftoverweth: ",leftoverweth);
        console.log("leftovercoin: ",leftovercoin);
        uint256 leftoverwethofryan = IERC20(weth).balanceOf(address(Ryan));
        uint256 leftovercoinofryan = IERC20(tokenstablecoin).balanceOf(address(Ryan));
        console.log("leftoverwethofryan: ",leftoverwethofryan);
        console.log("leftovercoinofryan: ",leftovercoinofryan);
        console.log("AmountEthToAddLiquidate : ",AmountEthToAddLiquidate);
        console.log("AmountEthToDepositToMintStableCoin : ",AmountEthToDepositToMintStableCoin);
        console.log("AmountStableCoinToAddLiquidate : ",AmountStableCoinToAddLiquidate);
        return pair;
    }

    function testRyanZappRemoveLiquidityWeth() public {
        (address pair) = testZapAddLiquidityWithWeth();
        vm.startPrank(Ryan);
        uint256 balance_weth_before_removeLiquidty_Ryan = IERC20(weth).balanceOf(address(Ryan));   
        console.log("weth balance BEFORE remove liquidity: ",balance_weth_before_removeLiquidty_Ryan);
        uint256 balance_lp_Ryan = IUniswapV2Pair(pair).balanceOf(address(Ryan));
        IERC20(pair).approve(address(uniswapv2ThirdParty), balance_lp_Ryan / 2);
        (uint256 wethamount2,uint256 coinamount2) = uniswapv2ThirdParty.zapRemoveLiquidity(weth, tokenstablecoin, balance_lp_Ryan / 2, 0, 0);
        uint256 balance_lp_Ryan2 = IUniswapV2Pair(pair).balanceOf(address(Ryan));
        console.log("LP ryan after remove burn half LP : ",balance_lp_Ryan2);

        IERC20(pair).approve(address(uniswapv2ThirdParty), balance_lp_Ryan2);
        (uint256 wethamount,uint256 coinamount) = uniswapv2ThirdParty.zapRemoveLiquidity(weth, tokenstablecoin, balance_lp_Ryan2, 0, 0);
        console.log("wethamout from zapremove: ",wethamount);
        console.log("coinamount from zapremove: ",coinamount);
        uint256 balance_weth_after_removeLiquidty_Ryan = IERC20(weth).balanceOf(address(Ryan));
        console.log("weth balance AFTER remove liquidity: ",balance_weth_before_removeLiquidty_Ryan);
        uint256 balance_coin_after_removeLiquidity_Ryan = IERC20(tokenstablecoin).balanceOf(address(Ryan));
        assert(20 ether - balance_weth_after_removeLiquidty_Ryan <= 1);
        assertEq(balance_coin_after_removeLiquidity_Ryan , 0);
        vm.stopPrank();
    }
    
    function testZapAddLiquidityWithStableCoin() RyanDepositWeth() RyanDepositWethAndMintStableCoin() public returns(address,uint256,uint256) {
        (address pair,uint256 balance_lp_alice,uint256 totaldscminted) = testAliceCanCreatePairAndAddLiquidity();
        uint256 stablecointToAdd = IERC20(tokenstablecoin).balanceOf(address(Ryan));
        vm.startPrank(Ryan);

        console.log("Ryan adding his coin balance to liquidity: ",stablecointToAdd);
        (uint liquidity,uint256 AmountEthToAddLiquidate, ,uint256 AmountStableCoinToAddLiquidate) = uniswapv2ThirdParty.zapAddLiquidity(tokenstablecoin,weth, tokenstablecoin, stablecointToAdd, 0, 0);
        console.log("Coin amount actually added: ",AmountStableCoinToAddLiquidate);
        console.log("weth converted from the other coin amount then add liquidity : ",AmountEthToAddLiquidate);
        vm.stopPrank();
        assertGt(IERC20(pair).balanceOf(address(Ryan)),0 , "Ryan receives no LP token");
        uint256 leftoverweth = IERC20(weth).balanceOf(address(uniswapv2ThirdParty));
        uint256 leftovercoin = IERC20(tokenstablecoin).balanceOf(address(uniswapv2ThirdParty));
        console.log("Uniswap weth balance after add liquidity: ",leftoverweth);
        console.log("Uniswap coin balance after add liquidity: ",leftovercoin);
        uint256 leftoverwethofryan = IERC20(weth).balanceOf(address(Ryan));
        uint256 leftovercoinofryan = IERC20(tokenstablecoin).balanceOf(address(Ryan));
        console.log("Ryan weth balance after add liquidity: ",leftoverwethofryan);
        console.log("Ryan coin balance after add liquidity: ",leftovercoinofryan);
        return (pair,stablecointToAdd,AmountStableCoinToAddLiquidate);
    }
    function testRyanZappRemoveLiquidityStableCoin() public {
        (address pair,uint256 stablecointToAdd ,) = testZapAddLiquidityWithStableCoin();
        vm.startPrank(Ryan);

        uint256 balance_coin_before_removeLiquidty_Ryan = IERC20(tokenstablecoin).balanceOf(address(Ryan));   
        console.log("Ryan coin balance BEFORE remove liquidity: ",balance_coin_before_removeLiquidty_Ryan);
        uint256 balance_weth_before_removeLiquidity_Ryan = IERC20(weth).balanceOf(address(Ryan));
        console.log("Ryan weth balance BEFORE remove liquidity: ",balance_weth_before_removeLiquidity_Ryan);

        uint256 balance_lp_Ryan = IUniswapV2Pair(pair).balanceOf(address(Ryan));

        IERC20(pair).approve(address(uniswapv2ThirdParty), balance_lp_Ryan);
        IERC20(weth).approve(address(uniswapv2ThirdParty), type(uint256).max);

        (uint256 wethamount,uint256 coinamount) = uniswapv2ThirdParty.zapRemoveLiquidity(weth, tokenstablecoin, balance_lp_Ryan, 0, 0);
        
        console.log("wethamout from zapremove: ",wethamount);
        console.log("coinamount from zapremove: ",coinamount);

        uint256 balance_coin_after_removeLiquidty_Ryan = IERC20(tokenstablecoin).balanceOf(address(Ryan));
        console.log("Ryan coin balance AFTER remove liquidity: ",balance_coin_after_removeLiquidty_Ryan);

        uint256 balance_weth_after_removeLiqudity_Ryan = IERC20(weth).balanceOf(address(Ryan));
        console.log("Ryan weth balance AFTER remove liquidity: ",balance_weth_after_removeLiqudity_Ryan);

        assertEq(balance_weth_after_removeLiqudity_Ryan , 10 ether); // Ryan mints 20 wethers ,uses 10 wether to deposit and mint stablecoin and do zapaddliqduity with stablecoin so when do zapremove ryan wether balance should be still 20 - 10 = 10;

        (uint256 totaldscminted,uint256 collateralvalueinusd) = engine.getAccountInformation(address(Ryan));
        console.log("Totaldsc minted at first: ",totaldscminted);
        console.log("collateralvalue at first: ",collateralvalueinusd);
        uint256 coinlost = totaldscminted - balance_coin_after_removeLiquidty_Ryan;
        console.log("coin lost: ",coinlost);

        assert(coinlost < 1e18);
        vm.stopPrank();
    }
    function testAliceSendCoinToRyan_RyanWithDraw_AlicePayDebt() AliceMintWeth() AliceDepositWethAndMintStableCoin()public{
        uint256 AliceCoinBalance = IERC20(tokenstablecoin).balanceOf(address(Alice));
        uint256 AliceCollateral = engine.getCollateralBalanceOfUser(address(Alice), weth);
        vm.prank(Alice);
        uint256 AliceDebt = engine.getStableCoinDebt();
        vm.prank(Alice);
        IERC20(tokenstablecoin).transfer(address(Ryan), AliceCoinBalance - 8 ether);
        uint256 RyanCoinBalance = IERC20(tokenstablecoin).balanceOf(address(Ryan));
        assertGt(RyanCoinBalance, 1 ether);
        vm.prank(Ryan);
        engine.withdrawWethorBtcFromCoin(type(uint256).max, weth);
        uint256 RyanWethBalance = IERC20(weth).balanceOf(address(Ryan));
        assertGt(RyanWethBalance, 1 ether);
        vm.prank(Alice);
        engine.PayStableCoinDebtYouMintedWithEthOrCollateralIfExist(AliceCoinBalance - 8 ether,weth);
        uint256 AliceCollateral2 = engine.getCollateralBalanceOfUser(address(Alice), weth);
        vm.prank(Alice);
        uint256 AliceDebt2 = engine.getStableCoinDebt();
        assertGt(AliceCollateral, AliceCollateral2);
        assertGt(AliceDebt, AliceDebt2);
    }
    function testAliceMintBtc() public{
        vm.prank(Alice);
        ITOKEN(wbtc).mint(address(Alice), 2 ether);
        uint256 AliceBalance = IERC20(wbtc).balanceOf(address(Alice));
        assertEq(AliceBalance, 2 ether);
    }
    function testRevokeROle() public{
        deploywbtc.revokeroleAndGrantNewAdmin(address(Alice));
        bool hasrole = wbtcContract.hasRole(DEFAULT_ADMIN_ROLE, address(Alice));
        assertEq(hasrole,true);
    }
}
