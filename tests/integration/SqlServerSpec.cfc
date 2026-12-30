component extends="tests.resources.AbstractIntegrationSpec" {

    private struct function getDatabase() {
        return {
            grammar: new qb.models.Grammars.SqlServerGrammar(),
            datasource: "qb_integration_sqlserver",
            quotedColumn: "[site.ID]"
        };
    }

}
