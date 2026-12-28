component extends="qb.models.Query.QueryBuilder" {

    public boolean function getPreventDuplicateJoins() {
        return true;
    }

    public any function getColumnFormatter() {
        return javacast( "null", "" );
    }

}
