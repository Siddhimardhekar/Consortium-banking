const hre = require("hardhat");
const fs = require("fs");

async function main() {
  console.log("KYC disabled: approveKyc script inactive.");
  return;
}

main()
  .then(() => process.exit(0))
  .catch((error) => {
    console.error(error);
    process.exit(1);
  });