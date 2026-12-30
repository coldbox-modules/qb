component extends="tests.resources.AbstractIntegrationSpec" {

    private struct function getDatabase() {
        return {
            grammar: new qb.models.Grammars.PostgresGrammar(),
            datasource: "qb_integration_postgres",
            quotedColumn: """siteID"""
        };
    }

}
