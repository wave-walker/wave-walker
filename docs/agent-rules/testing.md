# Testing

- Use Rails’ built-in Minitest suite under `test/`. Run `bin/rails test` for the regular suite and `bin/rails test:system` for browser tests.
- Use red, green, refactor for changes to behavior. Start with a focused test and confirm it fails for the expected reason. Implement the behavior, get the test passing, then refactor with the test green.
- Exercise public behavior. Cover every public method on models and plain Ruby objects and every conditional branch. Never test private methods directly or stub the object under test.
- Test the business rules Wave Walker enforces. Trust Rails and the database to implement built-in validations, constraints and transactions. Avoid tests whose only purpose is to verify those mechanisms. For example, check that a backtest records the correct execution time and skip assertions about which exception the adapter raises for a missing timestamp.
- Make setup, exercise, and verification clear. Tear down resources when the framework does not handle it.
- Put most coverage in model and domain tests, use Rails integration tests for HTTP behavior, and reserve system tests for important browser interactions such as starting an asset pair import and loading older chart data.
- Arrange prerequisites inside each test so readers can see the inputs. Avoid shared setup that hides dependencies.
- Use Rails fixtures for shared persisted records and keep them small. Build records in memory when the test does not need persistence. Use built-in assertions to check outcomes such as validation errors and record changes.
- Stub external HTTP at the boundary. Use the WebMock configuration in `test/test_helper.rb` to block real requests to external APIs.
