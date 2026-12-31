component extends="tests.resources.AbstractIntegrationSpec" {

    private struct function getDatabase() {
        return {
            grammar: new qb.models.Grammars.DerbyGrammar(),
            datasource: "qb_integration_derby",
            quotedColumn: """siteID"""
        };
    }

}
