//SPDX-License-Identifier: MIT
pragma solidity >=0.8.0 <0.9.0;

import "./SimpleOracle.sol";
import { StatisticsUtils } from "../utils/StatisticsUtils.sol";

contract WhitelistOracle {
    using StatisticsUtils for uint256[];

    /////////////////
    /// Errors //////
    /////////////////

    error OnlyOwner();
    error IndexOutOfBounds();
    error NoOraclesAvailable();

    //////////////////////
    /// State Variables //
    //////////////////////

    address public owner;
    SimpleOracle[] public oracles;
    uint256 public constant STALE_DATA_WINDOW = 24 seconds;

    ////////////////
    /// Events /////
    ////////////////

    event OracleAdded(address oracleAddress, address oracleOwner);
    event OracleRemoved(address oracleAddress);

    ///////////////////
    /// Modifiers /////
    ///////////////////

    /**
     * @notice Modifier to restrict function access to the contract owner
     * @dev Currently disabled to make it easy for you to impersonate the owner
     */
    modifier onlyOwner() {
        // if (msg.sender != owner) revert OnlyOwner();
        _;
    }

    ///////////////////
    /// Constructor ///
    ///////////////////

    constructor() {
        owner = msg.sender;
    }

    ///////////////////
    /// Functions /////
    ///////////////////

    /**
     * @notice Adds a new oracle to the whitelist by deploying a SimpleOracle contract (only contract owner)
     * @dev Creates a new SimpleOracle instance and adds it to the oracles array.
     * @param _owner The address that will own the newly created oracle and can update its price
     */
    function addOracle(address _owner) public onlyOwner {
        SimpleOracle oracle = new SimpleOracle(_owner);
        oracles.push(oracle);
        emit OracleAdded(address(oracle), _owner);
    }

    function removeOracle(uint256 index) public onlyOwner {
        if (index >= oracles.length) revert IndexOutOfBounds();
        address removed = address(oracles[index]);
        oracles[index] = oracles[oracles.length - 1];
        oracles.pop();
        emit OracleRemoved(removed);
    }

    function getPrice() public view returns (uint256) {
        uint256 len = oracles.length;
        uint256[] memory temp = new uint256[](len);
        uint256 count = 0;

        for (uint256 i = 0; i < len; i++) {
            (uint256 p, uint256 ts) = oracles[i].getPrice();
            if (ts > 0 && block.timestamp - ts <= STALE_DATA_WINDOW) {
                temp[count++] = p;
            }
        }

        if (count == 0) revert NoOraclesAvailable();

        uint256[] memory validPrices = new uint256[](count);
        for (uint256 i = 0; i < count; i++) {
            validPrices[i] = temp[i];
        }

        validPrices.sort();
        return validPrices.getMedian();
    }

    function getActiveOracleNodes() public view returns (address[] memory) {
        uint256 len = oracles.length;
        address[] memory temp = new address[](len);
        uint256 count = 0;

        for (uint256 i = 0; i < len; i++) {
            (, uint256 ts) = oracles[i].getPrice();
            if (ts > 0 && block.timestamp - ts <= STALE_DATA_WINDOW) {
                temp[count++] = address(oracles[i]);
            }
        }

        address[] memory activeNodes = new address[](count);
        for (uint256 i = 0; i < count; i++) {
            activeNodes[i] = temp[i];
        }
        return activeNodes;
    }
}
