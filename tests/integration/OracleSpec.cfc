component extends="tests.resources.AbstractIntegrationSpec" {

    private struct function getDatabase() {
        return {
            grammar: new qb.models.Grammars.OracleGrammar(),
            datasource: "qb_integration_oracle",
            quotedColumn: """siteID"""
        };
    }

}
