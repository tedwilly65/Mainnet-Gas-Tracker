import { describe, expect, it } from "vitest";

const accounts = simnet.getAccounts();
const deployer = accounts.get("deployer")!;
const user1 = accounts.get("wallet_1")!;
const user2 = accounts.get("wallet_2")!;

describe("Real-time Gas Estimator Contract", () => {
  describe("Basic Gas Estimation", () => {
    it("should estimate gas for a new contract", () => {
      const response = simnet.callPublicFn(
        "real-time-gas",
        "estimate-gas",
        [
          `'${user1}`,
          `"test-function"`,
          `"test-params"`
        ],
        deployer
      );

      expect(response.result).toBeOk();
      const result = response.result.expectOk().expectTuple();
      expect(result["estimation-id"]).toBeUint(1);
      expect(result["estimated-gas"]).toBeUint();
      expect(result["confidence-score"]).toBeUint();
      expect(result["network-congestion"]).toBeUint(1);
    });

    it("should increment estimation IDs correctly", () => {
      // First estimation
      simnet.callPublicFn(
        "real-time-gas",
        "estimate-gas",
        [`'${user1}`, `"function1"`, `"params1"`],
        deployer
      );

      // Second estimation
      const response = simnet.callPublicFn(
        "real-time-gas",
        "estimate-gas",
        [`'${user1}`, `"function2"`, `"params2"`],
        deployer
      );

      const result = response.result.expectOk().expectTuple();
      expect(result["estimation-id"]).toBeUint(2);
    });

    it("should fail when API calls are exhausted for free users", () => {
      // Make 100 calls to exhaust free tier
      for (let i = 0; i < 100; i++) {
        simnet.callPublicFn(
          "real-time-gas",
          "estimate-gas",
          [`'${user1}`, `"test-function"`, `"test-params"`],
          user1
        );
      }

      // 101st call should fail
      const response = simnet.callPublicFn(
        "real-time-gas",
        "estimate-gas",
        [`'${user1}`, `"test-function"`, `"test-params"`],
        user1
      );

      expect(response.result).toBeErr(100);
    });
  });

  describe("Network Metrics Management", () => {
    it("should allow admin to update network metrics", () => {
      const response = simnet.callPublicFn(
        "real-time-gas",
        "update-network-metrics",
        ["u1000", "u500", "u2000", "u2"],
        deployer
      );

      expect(response.result).toBeOk(true);
    });

    it("should reject non-admin network metric updates", () => {
      const response = simnet.callPublicFn(
        "real-time-gas",
        "update-network-metrics",
        ["u1000", "u500", "u2000", "u2"],
        user1
      );

      expect(response.result).toBeErr(100);
    });

    it("should return current network status", () => {
      simnet.callPublicFn(
        "real-time-gas",
        "update-network-metrics",
        ["u1000", "u500", "u2000", "u3"],
        deployer
      );

      const response = simnet.callReadOnlyFn(
        "real-time-gas",
        "get-network-status",
        [],
        deployer
      );

      const result = response.result.expectOk().expectTuple();
      expect(result["congestion-level"]).toBeUint(3);
      expect(result["base-gas-price"]).toBeUint(1000);
    });
  });

  describe("Contract Analysis", () => {
    it("should allow contract owner to analyze contract", () => {
      const response = simnet.callPublicFn(
        "real-time-gas",
        "analyze-contract",
        [`'${user1}`],
        deployer
      );

      const result = response.result.expectOk().expectTuple();
      expect(result["average-gas-cost"]).toBeUint(2000);
      expect(result["function-count"]).toBeUint(5);
      expect(result["complexity-score"]).toBeUint(2);
      expect(result["verified"]).toBeBool(false);
    });

    it("should allow contract to analyze itself", () => {
      const response = simnet.callPublicFn(
        "real-time-gas",
        "analyze-contract",
        [`'${user1}`],
        user1
      );

      expect(response.result).toBeOk();
    });

    it("should reject unauthorized contract analysis", () => {
      const response = simnet.callPublicFn(
        "real-time-gas",
        "analyze-contract",
        [`'${user1}`],
        user2
      );

      expect(response.result).toBeErr(100);
    });
  });

  describe("Actual Gas Updates", () => {
    it("should update actual gas costs and calculate accuracy", () => {
      const estimateResponse = simnet.callPublicFn(
        "real-time-gas",
        "estimate-gas",
        [`'${user1}`, `"test-function"`, `"test-params"`],
        user1
      );

      const estimationId = estimateResponse.result.expectOk().expectTuple()["estimation-id"];

      const updateResponse = simnet.callPublicFn(
        "real-time-gas",
        "update-actual-gas",
        [`u${estimationId}`, "u1500"],
        user1
      );

      const result = updateResponse.result.expectOk().expectTuple();
      expect(result["accuracy"]).toBeUint();
      expect(result["gas-difference"]).toBeUint();
      expect(result["was-overestimate"]).toBeBool();
    });

    it("should fail to update non-existent estimation", () => {
      const response = simnet.callPublicFn(
        "real-time-gas",
        "update-actual-gas",
        ["u999", "u1500"],
        user1
      );

      expect(response.result).toBeErr(101);
    });
  });

  describe("Batch Estimation", () => {
    it("should process batch estimation for premium users", () => {
      simnet.callPublicFn(
        "real-time-gas",
        "subscribe",
        ["u2", "u1000"],
        user1
      );

      const calls = `(list {contract: '${user2}, function: "func1", params: "params1"} {contract: '${user2}, function: "func2", params: "params2"})`;

      const response = simnet.callPublicFn(
        "real-time-gas",
        "estimate-gas-batch",
        [calls],
        user1
      );

      expect(response.result).toBeOk();
    });

    it("should reject batch estimation for free tier users", () => {
      const calls = `(list {contract: '${user2}, function: "func1", params: "params1"})`;

      const response = simnet.callPublicFn(
        "real-time-gas",
        "estimate-gas-batch",
        [calls],
        user1
      );

      expect(response.result).toBeErr(100);
    });
  });

  describe("Subscription Management", () => {
    it("should allow users to subscribe to premium tiers", () => {
      const response = simnet.callPublicFn(
        "real-time-gas",
        "subscribe",
        ["u1", "u1000"],
        user1
      );

      expect(response.result).toBeOk(true);

      const userStats = simnet.callReadOnlyFn(
        "real-time-gas",
        "get-user-stats",
        [`'${user1}`],
        deployer
      );

      const stats = userStats.result.expectSome().expectTuple();
      expect(stats["subscription-tier"]).toBeUint(1);
      expect(stats["api-calls-remaining"]).toBeUint(1000);
    });
  });

  describe("Read-only Functions", () => {
    it("should get gas estimate for specific contract and function", () => {
      const response = simnet.callReadOnlyFn(
        "real-time-gas",
        "get-gas-estimate",
        [`'${user1}`, `"test-function"`],
        deployer
      );

      const result = response.result.expectOk().expectTuple();
      expect(result["base-gas"]).toBeUint();
      expect(result["network-adjusted"]).toBeUint();
      expect(result["confidence"]).toBeUint();
    });

    it("should get contract profile with default values", () => {
      const response = simnet.callReadOnlyFn(
        "real-time-gas",
        "get-contract-profile",
        [`'${user1}`],
        deployer
      );

      const result = response.result.expectTuple();
      expect(result["average-gas-cost"]).toBeUint(1000);
      expect(result["function-count"]).toBeUint(0);
      expect(result["complexity-score"]).toBeUint(1);
      expect(result["verified"]).toBeBool(false);
    });

    it("should return none for new user stats", () => {
      const response = simnet.callReadOnlyFn(
        "real-time-gas",
        "get-user-stats",
        [`'${user1}`],
        deployer
      );

      expect(response.result).toBeNone();
    });

    it("should get estimation history after making estimation", () => {
      simnet.callPublicFn(
        "real-time-gas",
        "estimate-gas",
        [`'${user1}`, `"test-function"`, `"test-params"`],
        user1
      );

      const response = simnet.callReadOnlyFn(
        "real-time-gas",
        "get-estimation-history",
        [`'${user1}`, "u1"],
        deployer
      );

      const result = response.result.expectSome().expectTuple();
      expect(result["contract-address"]).toBePrincipal(user1);
      expect(result["function-name"]).toBeAscii("test-function");
      expect(result["parameters"]).toBeAscii("test-params");
    });
  });

  describe("Admin Functions", () => {
    it("should allow admin to set base gas price", () => {
      const response = simnet.callPublicFn(
        "real-time-gas",
        "set-base-gas-price",
        ["u2000"],
        deployer
      );

      expect(response.result).toBeOk(true);
    });

    it("should reject non-admin base gas price updates", () => {
      const response = simnet.callPublicFn(
        "real-time-gas",
        "set-base-gas-price",
        ["u2000"],
        user1
      );

      expect(response.result).toBeErr(100);
    });

    it("should allow admin to set accuracy threshold", () => {
      const response = simnet.callPublicFn(
        "real-time-gas",
        "set-accuracy-threshold",
        ["u90"],
        deployer
      );

      expect(response.result).toBeOk(true);
    });

    it("should reject invalid accuracy threshold", () => {
      const response = simnet.callPublicFn(
        "real-time-gas",
        "set-accuracy-threshold",
        ["u150"],
        deployer
      );

      expect(response.result).toBeErr(101);
    });
  });

  describe("Edge Cases and Complex Scenarios", () => {
    it("should handle different parameter complexities", () => {
      const shortParams = simnet.callPublicFn(
        "real-time-gas",
        "estimate-gas",
        [`'${user1}`, `"test-function"`, `"short"`],
        deployer
      );

      const longParams = simnet.callPublicFn(
        "real-time-gas",
        "estimate-gas",
        [`'${user1}`, `"test-function"`, `"${"very-long-parameter-string-that-should-increase-complexity".repeat(10)}"`],
        deployer
      );

      const shortGas = Number(shortParams.result.expectOk().expectTuple()["estimated-gas"]);
      const longGas = Number(longParams.result.expectOk().expectTuple()["estimated-gas"]);

      expect(longGas).toBeGreaterThan(shortGas);
    });

    it("should apply congestion multipliers correctly", () => {
      const estimates = [];

      for (let congestion = 1; congestion <= 4; congestion++) {
        simnet.callPublicFn(
          "real-time-gas",
          "update-network-metrics",
          [`u${1000 + congestion}`, "u500", "u2000", `u${congestion}`],
          deployer
        );

        const response = simnet.callPublicFn(
          "real-time-gas",
          "estimate-gas",
          [`'${user1}`, `"test-function"`, `"test-params"`],
          deployer
        );

        estimates.push(Number(response.result.expectOk().expectTuple()["estimated-gas"]));
      }

      // Each congestion level should result in higher estimates
      expect(estimates[1]).toBeGreaterThan(estimates[0]); // Medium > Low
      expect(estimates[2]).toBeGreaterThan(estimates[1]); // High > Medium  
      expect(estimates[3]).toBeGreaterThan(estimates[2]); // Extreme > High
    });

    it("should handle accuracy calculations correctly", () => {
      const estimateResponse = simnet.callPublicFn(
        "real-time-gas",
        "estimate-gas",
        [`'${user1}`, `"test-function"`, `"test-params"`],
        user1
      );

      const estimationId = estimateResponse.result.expectOk().expectTuple()["estimation-id"];
      const estimatedGas = Number(estimateResponse.result.expectOk().expectTuple()["estimated-gas"]);

      // Test exact match (100% accuracy)
      const exactMatch = simnet.callPublicFn(
        "real-time-gas",
        "update-actual-gas",
        [`u${estimationId}`, `u${estimatedGas}`],
        user1
      );

      const exactResult = exactMatch.result.expectOk().expectTuple();
      expect(exactResult["accuracy"]).toBeUint(100);
      expect(exactResult["gas-difference"]).toBeUint(0);
    });

    it("should track user statistics over multiple estimations", () => {
      // Make subscription first
      simnet.callPublicFn(
        "real-time-gas",
        "subscribe",
        ["u1", "u1000"],
        user1
      );

      // Make multiple estimations
      for (let i = 0; i < 5; i++) {
        simnet.callPublicFn(
          "real-time-gas",
          "estimate-gas",
          [`'${user1}`, `"function${i}"`, `"params${i}"`],
          user1
        );
      }

      const userStats = simnet.callReadOnlyFn(
        "real-time-gas",
        "get-user-stats",
        [`'${user1}`],
        deployer
      );

      const stats = userStats.result.expectSome().expectTuple();
      expect(stats["total-estimations"]).toBeUint(5);
      expect(Number(stats["api-calls-remaining"])).toBeLessThan(1000);
    });
  });
});