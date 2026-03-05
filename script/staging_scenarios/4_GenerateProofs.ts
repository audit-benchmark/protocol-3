import { StandardMerkleTree } from "@openzeppelin/merkle-tree";
import { readFileSync, writeFileSync } from "fs";
import { parseEther, AbiCoder, toBigInt } from "ethers";


const accountsJson = JSON.parse(readFileSync("script/staging_scenarios/data/accounts.json", "utf8"));

const accounts = Object.entries(accountsJson).filter(([key, _]) => {
    return key.includes("project");
}).map(([key, value]) => {
    return ["0xff", value, parseEther("1000").toString(), parseEther("1000").toString()];
});


const tree = StandardMerkleTree.of(accounts, ["bytes1", "address", "uint256", "uint256"]);

console.log('Merkle Root:', tree.root);

type Proof = {
    address: string,
    epoch: string,
    rewards: string,
    stake: string,
    proof: string[]
}

let res: Proof[]= [];
let abiEncoder = AbiCoder.defaultAbiCoder();
for (const [key, value] of tree.entries()) {
    console.log(key, value);
    res[key] = {
        address: value[1] as string,
        epoch: "0",
        rewards: abiEncoder.encode(["uint256"], [toBigInt(value[2] as string)]),
        stake: abiEncoder.encode(["uint256"], [toBigInt(value[3] as string)]),
        proof: tree.getProof(key)
    }
}
writeFileSync("script/staging_scenarios/data/proof.json", JSON.stringify(res, null, 2));

writeFileSync("script/staging_scenarios/data/root.json", JSON.stringify([{root: tree.root}], null, 2));