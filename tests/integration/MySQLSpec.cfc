component extends="tests.resources.AbstractIntegrationSpec" {

    private struct function getDatabase() {
        return {
            grammar: new qb.models.Grammars.MySQLGrammar(),
            datasource: "qb_integration_mysql",
            quotedColumn: "`site.ID`"
        };
    }

}
