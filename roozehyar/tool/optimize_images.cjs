#!/usr/bin/env node
'use strict';

// Rebuild only from the canonical PNG/JPG artwork, never from bundled WebP.
const fs = require('node:fs');
const path = require('node:path');
const crypto = require('node:crypto');
const config = require('./image_optimization_manifest.json');

const repository = path.resolve(__dirname, '..', '..');
const sourceDirectory = path.resolve(repository, config.sourceDirectory);
const assetDirectory = path.resolve(repository, config.assetDirectory);
const outputChecksums = path.join(__dirname, 'optimized_images.sha256');
const write = process.argv.includes('--write');
if (process.argv.slice(2).some(arg => !['--write', '--verify'].includes(arg))) {
  throw new Error('Usage: node tool/optimize_images.cjs [--verify | --write]');
}
if (write && process.argv.includes('--verify')) {
  throw new Error('Choose --verify or --write.');
}

function assertDirectory(directory, expectedRelative) {
  const expected = path.resolve(repository, expectedRelative);
  const relative = path.relative(repository, directory);
  if (directory !== expected || relative.startsWith('..') || path.isAbsolute(relative)) {
    throw new Error(`Directory is outside its exact repository target: ${directory}`);
  }
  const actual = fs.realpathSync(directory);
  const actualRelative = path.relative(fs.realpathSync(repository), actual);
  if (actualRelative.startsWith('..') || path.isAbsolute(actualRelative)) {
    throw new Error(`Directory resolves outside the repository: ${directory}`);
  }
}
assertDirectory(sourceDirectory, config.sourceDirectory);
assertDirectory(assetDirectory, config.assetDirectory);

const bundledSharp = 'C:/Users/PC/.cache/codex-runtimes/codex-primary-runtime/dependencies/node/node_modules/sharp';
let sharp;
if (process.env.FASTINO_SHARP_MODULE) {
  sharp = require(process.env.FASTINO_SHARP_MODULE);
} else if (fs.existsSync(bundledSharp)) {
  sharp = require(bundledSharp);
} else {
  // Supports an existing Sharp installation on another development machine.
  sharp = require('sharp');
}
sharp.cache({memory: 96, files: 0, items: 48});
sharp.concurrency(2);

function sha256(bytes) {
  return crypto.createHash('sha256').update(bytes).digest('hex');
}
function readChecksums(file) {
  const checksums = new Map();
  for (const line of fs.readFileSync(file, 'utf8').trim().split(/\r?\n/)) {
    const match = /^([a-f0-9]{64})  ([A-Za-z0-9_-]+\.(?:png|jpg|webp))$/.exec(line);
    if (!match || checksums.has(match[2])) throw new Error(`Invalid checksum entry in ${file}`);
    checksums.set(match[2], match[1]);
  }
  return checksums;
}
function exactFile(directory, name) {
  const file = path.resolve(directory, name);
  if (path.dirname(file) !== directory) throw new Error(`Invalid asset filename: ${name}`);
  return file;
}
function verifyPixels(source, encoded, filename, lossless) {
  if (source.info.width !== encoded.info.width || source.info.height !== encoded.info.height) {
    throw new Error(`Image dimensions changed: ${filename}`);
  }
  for (let offset = 0; offset < source.data.length; offset += 4) {
    if (source.data[offset + 3] !== encoded.data[offset + 3]) {
      throw new Error(`Alpha changed: ${filename}`);
    }
    if (lossless && source.data[offset + 3] > 0) {
      for (let channel = 0; channel < 3; channel++) {
        if (source.data[offset + channel] !== encoded.data[offset + channel]) {
          throw new Error(`Lossless visible RGB changed: ${filename}`);
        }
      }
    }
  }
}

(async () => {
  const sourceChecksums = readChecksums(path.join(sourceDirectory, 'SHA256SUMS'));
  const expectedOutputs = fs.existsSync(outputChecksums) ? readChecksums(outputChecksums) : null;
  const sources = fs.readdirSync(sourceDirectory).filter(name => /\.(png|jpg)$/.test(name)).sort();
  if (sources.length !== config.assetCount || sourceChecksums.size !== config.assetCount) {
    throw new Error('Canonical image inventory does not match the manifest.');
  }
  if (!write && (!expectedOutputs || expectedOutputs.size !== config.assetCount)) {
    throw new Error('Bundled output checksums are missing or incomplete.');
  }
  const stems = new Set(sources.map(name => path.parse(name).name));
  if (stems.size !== sources.length) throw new Error('Canonical image stems are duplicated.');
  const lossless = new Set(config.losslessImages);
  const highQuality = new Set(config.quality85Images);
  for (const key of [...lossless, ...highQuality]) {
    if (!stems.has(key)) throw new Error(`Configured image does not exist: ${key}`);
  }
  const assetNames = new Set(fs.readdirSync(assetDirectory));
  const wantedNames = new Set(sources.map(name => path.parse(name).name + '.webp'));
  for (const name of assetNames) {
    if (/\.(png|jpe?g|webp)$/i.test(name) && !wantedNames.has(name)) {
      throw new Error(`Unexpected bundled image: ${name}`);
    }
  }
  const validatedSources = new Map();
  // Check all sources before --write changes any output.
  for (const name of sources) {
    const bytes = fs.readFileSync(exactFile(sourceDirectory, name));
    if (sha256(bytes) !== sourceChecksums.get(name)) throw new Error(`Canonical image checksum changed: ${name}`);
    validatedSources.set(name, bytes);
  }
  const hashes = [];
  const counts = {q80: 0, q85: 0, lossless: 0};
  let totalBytes = 0;
  let changed = 0;
  for (const name of sources) {
    const stem = path.parse(name).name;
    const outputName = stem + '.webp';
    const output = exactFile(assetDirectory, outputName);
    const originalBytes = validatedSources.get(name);
    const isLossless = lossless.has(stem);
    const profile = isLossless ? 'lossless' : highQuality.has(stem) ? 'q85' : 'q80';
    counts[profile]++;
    const options = isLossless
      ? {lossless: true, effort: config.effort}
      : {quality: highQuality.has(stem) ? 85 : config.quality, alphaQuality: 100, effort: config.effort, smartSubsample: true};
    const encodedBytes = write
      ? await sharp(originalBytes).webp(options).toBuffer()
      : fs.readFileSync(output);
    const encodedHash = sha256(encodedBytes);
    if (!write && encodedHash !== expectedOutputs.get(outputName)) {
      throw new Error(`Bundled image checksum changed: ${outputName}`);
    }
    const original = await sharp(originalBytes).ensureAlpha().raw().toBuffer({resolveWithObject: true});
    const encoded = await sharp(encodedBytes).ensureAlpha().raw().toBuffer({resolveWithObject: true});
    verifyPixels(original, encoded, name, isLossless);
    if (write && (!fs.existsSync(output) || sha256(fs.readFileSync(output)) !== encodedHash)) {
      const temporary = output + '.tmp';
      fs.writeFileSync(temporary, encodedBytes, {flag: 'wx'});
      fs.renameSync(temporary, output);
      changed++;
    }
    totalBytes += encodedBytes.length;
    hashes.push(`${encodedHash}  ${outputName}`);
  }
  const checksumText = hashes.join('\n') + '\n';
  if (write && (!fs.existsSync(outputChecksums) || fs.readFileSync(outputChecksums, 'utf8') !== checksumText)) {
    fs.writeFileSync(outputChecksums, checksumText);
  }
  console.log(JSON.stringify({mode: write ? 'write' : 'verify',assetCount: sources.length,totalBytes,counts,changed,dimensionsPreserved: true,alphaPreserved: true,losslessVisibleRgbPreserved: true,encoderVersions: {sharp: sharp.versions.sharp,webp: sharp.versions.webp}}, null, 2));
})().catch(error => {
  console.error(error.message);
  process.exitCode = 1;
});
