const utils = require('./utils');

// dummy jest XD
let passCount = 0, failCount = 0;
let bAllSuccess = true;

describe("calcWaveSize", () => {
  it("(2, 2, 3, 12)", () => {
    const actually = utils.calcWaveSize(2, 2, 3, 12);
    // 32 * 1.7 * (4.5 + 6 * 0.211718) = 313.9; KF2 stores WaveTotalAI as an int (truncates)
    const expected = 313;
    expect(actually).toBe(expected);
  });
});

describe("analyzeWave", () => {
  it("should parse correctly", () => {
    const waveDef = '3GF*_2FP!,1CY_10CR';
    const waveSize = 314;
    const expectedOutput = {
      'Gorefiend': 60,
      'Fleshpound': 40,
      'Cyst': 20,
      'Crawler': 194
    };
    const empty = () => ({ category: {}, type: {}, group: {} });
    const { waveAnalysis } = utils.analyzeWave(waveDef, waveSize, empty());
    const counts = {};
    for (const zed of Object.keys(waveAnalysis.type)) counts[zed] = waveAnalysis.type[zed].num;
    expect(counts).toEqual(expectedOutput);
  });
});

function describe(description, testSuite){
  console.log('---------------------------------------------------');
  console.log(description);
  testSuite();
  
  console.log(`\t${passCount} passed\t${failCount} failed\n`);
  if(failCount > 0){
    bAllSuccess = false;
  }
  passCount = 0;
  failCount = 0;
}

function it(description, test){
  test();
  process.stdout.write(`  ${description}\n`);
}

// Regression cases (ROADMAP #24): pin the parser's current results so a change shows up.
describe("extractDefsByGameLen", () => {
  it("7 waves -> short keeps waves 1, 3, 5, 7", () => {
    expect(utils.extractDefsByGameLen(['a','b','c','d','e','f','g'], 0)).toEqual(['a','c','e','g']);
  });
  it("10 waves -> medium keeps 7 waves", () => {
    expect(utils.extractDefsByGameLen(['a','b','c','d','e','f','g','h','i','j'], 1)).toEqual(['a','b','d','f','g','i','j']);
  });
});

describe("calcWaveSize boundaries", () => {
  it("first long wave, WSF 1", () => { expect(utils.calcWaveSize(0, 2, 3, 1)).toBe(42); });
  it("last long wave, WSF 6", () => { expect(utils.calcWaveSize(9, 2, 3, 6)).toBe(321); });
  it("last short wave, WSF 12", () => { expect(utils.calcWaveSize(3, 0, 3, 12)).toBe(411); });
  it("last medium wave, Suicidal, WSF 1", () => { expect(utils.calcWaveSize(6, 1, 2, 1)).toBe(54); });
});

describe("analyzeWave mixed squads", () => {
  it("large and trash in one wave", () => {
    const empty = () => ({ category: {}, type: {}, group: {} });
    const { waveAnalysis } = utils.analyzeWave('2SC_1FP,4CY', 100, empty());
    const counts = {};
    for (const zed of Object.keys(waveAnalysis.type)) counts[zed] = waveAnalysis.type[zed].num;
    expect(counts).toEqual({ 'Scrake': 30, 'Fleshpound': 14, 'Cyst': 56 });
  });
});

function expect(expection){
  // processes to be executed after judging correctness
  const processBasedOnResult = (bCorrectlyExpected, destination) => {
    if(bCorrectlyExpected){
      process.stdout.write('\t\u2714');
      ++passCount;
    }
    else{
      process.stdout.write('\t');
      console.log(expection);
      console.log(`\tis expected to be`);
      process.stdout.write('\t');
      console.log(destination);
      process.stdout.write('\t\u2716');
      ++failCount;
    }
  };

  // complete corresponding
  const toBe = (destination) => {
    processBasedOnResult(expection === destination, destination);
  };

  // for array and object
  const toEqual = (destination) => {
    if(Array.isArray(destination)){
      processBasedOnResult(deepEqual(expection, destination), destination);
    }
    else if(typeof destination === 'object'){
      processBasedOnResult(deepEqual(expection, destination), destination);
    }
    else{
      console.error("Unexpected destination");
    }
  };

  return {
    toBe,
    toEqual
  };
}

function deepEqual(obj1, obj2){
  // complete corresponding
  if(obj1 === obj2){
    return true;
  }

  // keys
  const keys1 = Object.keys(obj1);
  const keys2 = Object.keys(obj2);

  // difference length of keys means unmatch of objects
  if(keys1.length !== keys2.length || keys1.length === 0){
    return false;
  }

  // compare
  for(let key of keys1){
    if(!keys2.includes(key) || !deepEqual(obj1[key], obj2[key])){
      return false;
    }
  }
  return true;
}

if(!bAllSuccess){
  process.exitCode = 1;
}

console.log(
  bAllSuccess
    ? '\u2714  All tests passed successfully.'
    : '\u2716  Some tests failed.'
);
console.log('---------------------------------------------------');