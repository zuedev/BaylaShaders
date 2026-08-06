import fs from "node:fs";

// make sure we're running this with Deno runtime
if (typeof Deno === "undefined")
  throw new Error("This script must be run with Deno.");

const version = await fs
  .readFileSync("BaylaASCII.shader", "utf-8")
  .match(
    /_BASCII_Version\s*\(\s*"Version"\s*,\s*Vector\s*\)\s*=\s*\((\d+),\s*(\d+),\s*(\d+),\s*(\d+)\)/,
  );

const releaseFolder = `release/BaylaASCII_v${version[1]}.${version[2]}.${version[3]}`;

await fs.mkdirSync(releaseFolder, { recursive: true });

await fs.copyFileSync(
  "BaylaASCII.shader",
  `${releaseFolder}/BaylaASCII_v${version[1]}.${version[2]}.${version[3]}.shader`,
);
await fs.copyFileSync(
  "README.md",
  `${releaseFolder}/README_v${version[1]}.${version[2]}.${version[3]}.md`,
);

// remove the first 2 lines of the README file
const readmeContent = await fs.readFileSync(
  `${releaseFolder}/README_v${version[1]}.${version[2]}.${version[3]}.md`,
  "utf-8",
);
const readmeLines = readmeContent.split("\n");
readmeLines.shift();
readmeLines.shift();
await fs.writeFileSync(
  `${releaseFolder}/README_v${version[1]}.${version[2]}.${version[3]}.md`,
  readmeLines.join("\n"),
);
