
const hre=require("hardhat"); const fs=require("fs"), path=require("path");
async function main(){
 const [seller,buyer]=await hre.ethers.getSigners();
 const PMD=await hre.ethers.getContractFactory("PriMEDealAgg"); const contract=await PMD.deploy(); await contract.deployed();
 const dir=path.join(__dirname,"../src/zkp/agg_test");
 const proof=JSON.parse(fs.readFileSync(path.join(dir,"proof.json"),"utf8")); const pub=JSON.parse(fs.readFileSync(path.join(dir,"public.json"),"utf8"));
 const a=[proof.pi_a[0],proof.pi_a[1]], b=[[proof.pi_b[0][1],proof.pi_b[0][0]],[proof.pi_b[1][1],proof.pi_b[1][0]]], c=[proof.pi_c[0],proof.pi_c[1]];
 console.log("pub len",pub.length,"view",await contract.verifyProof(a,b,c,pub));
 const sid=hre.ethers.utils.formatBytes32String("agg1"); const value=hre.ethers.utils.parseEther("0.1");
 let tx=await contract.connect(seller).list(sid,{value}); let r=await tx.wait(); console.log("list gas",r.gasUsed.toString());
 console.log("verify estimate",(await contract.estimateGas.verifyProof(a,b,c,pub)).toString());
 tx=await contract.connect(buyer).buy(sid,a,b,c,pub,{value}); r=await tx.wait(); console.log("buy gas",r.gasUsed.toString(),"logs",r.logs.length,"active",(await contract.listings(sid)).active);
 const sid2=hre.ethers.utils.formatBytes32String("agg2"); await (await contract.connect(seller).list(sid2,{value})).wait();
 try{ await contract.connect(buyer).buy(sid2,a,b,c,[0],{value}); console.log("invalid accepted"); }catch(e){ console.log("invalid reverted"); }
}
main().catch(e=>{console.error(e);process.exit(1)});
