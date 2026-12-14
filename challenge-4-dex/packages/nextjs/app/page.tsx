"use client";

import Image from "next/image";
import Link from "next/link";
import { Address } from "@scaffold-ui/components";
import type { NextPage } from "next";
import { useAccount } from "wagmi";
import { BugAntIcon, MagnifyingGlassIcon } from "@heroicons/react/24/outline";
import { useTargetNetwork } from "~~/hooks/scaffold-eth";

const Home: NextPage = () => {
  const { address: connectedAddress } = useAccount();
  const { targetNetwork } = useTargetNetwork();

  return (
    <div className="flex items-center flex-col grow pt-10">
      <div className="px-5">
        <h1 className="text-center">
          <span className="block text-2xl mb-2">Welcome to</span>
          <span className="block text-4xl font-bold">Scaffold-ETH 2</span>
          <span className="block text-xl font-bold">(Speedrun Ethereum Challenge: Dex extension)</span>
        </h1>
        <div className="flex justify-center items-center space-x-2 flex-col">
          <p className="my-2 font-medium">Connected Address:</p>
          <Address address={connectedAddress} chain={targetNetwork} />
        </div>

        <div className="flex items-center flex-col flex-grow pt-10">
          <div className="px-5">
            <h1 className="text-center mb-6">
              <span className="block text-2xl mb-2">Speedrun Ethereum</span>
              <span className="block text-4xl font-bold">Challenge: ⚖️ Build a DEX</span>
            </h1>
            <div className="flex flex-col items-center justify-center">
              <Image
                src="/hero.png"
                width="727"
                height="231"
                alt="challenge banner"
                className="border-4 border-primary"
              />
              <div className="max-w-3xl">
                <p className="text-center text-lg mt-8">
                  💵 Build an exchange that swaps ETH to tokens and tokens to ETH. 💰 This is possible because the smart
                  contract holds reserves of both assets and has a price function based on the ratio of the reserves.
                  Liquidity providers are issued a token that represents their share of the reserves and fees.
                </p>
                <p className="text-center text-lg">
                  🌟 The final deliverable is an app that allows users to seamlessly trade ERC20 BALLOONS ($BAL) with
                  ETH in a decentralized manner. Users will be able to connect their wallets, view their token balances,
                  and buy or sell their tokens according to a price formula! Submit the url on{" "}
                  <a href="https://speedrunethereum.com/" target="_blank" rel="noreferrer" className="underline">
                    SpeedrunEthereum.com
                  </a>{" "}
                  !
                </p>
              </div>
            </div>
          </div>
        </div>
      </div>

      <div className="grow bg-base-300 w-full mt-16 px-8 py-12">
        <div className="flex justify-center items-center gap-12 flex-col md:flex-row">
          <div className="flex flex-col bg-base-100 border border-base-300 px-10 py-10 text-center items-center max-w-xs">
            <BugAntIcon className="h-8 w-8" />
            <p>
              Tinker with your smart contract using the{" "}
              <Link href="/debug" className="link">
                Debug Contracts
              </Link>{" "}
              tab.
            </p>
          </div>
          <div className="flex flex-col bg-base-100 border border-base-300 px-10 py-10 text-center items-center max-w-xs">
            <MagnifyingGlassIcon className="h-8 w-8" />
            <p>
              Explore your local transactions with the{" "}
              <Link href="/blockexplorer" className="link">
                Block Explorer
              </Link>{" "}
              tab.
            </p>
          </div>
        </div>
      </div>
    </div>
  );
};

export default Home;
