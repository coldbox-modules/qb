component extends="tests.resources.AbstractIntegrationSpec" {

    private struct function getDatabase() {
        return {
            grammar: new qb.models.Grammars.SQLiteGrammar(),
            datasource: "qb_integration_sqlite",
            quotedColumn: """site.ID"""
        };
    }

}
