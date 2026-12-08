const { ethers } = require("hardhat");

async function main() {
  console.log("Deploying LendingPool...");

  const Factory = await ethers.getContractFactory("LendingPool");
  const contract = await Factory.deploy();
  await contract.deployed();

  console.log("LendingPool deployed to:", contract.address);
}

main().then(() => process.exit(0)).catch((error) => { console.error(error); process.exit(1); });
