component extends="qb.models.Query.QueryBuilder" {

    public QueryBuilder function newQuery() {
        var seeded = super.newQuery();
        seeded.setAggregate( { functionName: "count" } );
        seeded
            .select( "seed" )
            .join( "teams", "teams.id", "users.team_id" )
            .whereNull( "deleted_at" )
            .groupBy( "team_id" )
            .havingRaw( "COUNT(*) > 0" )
            .union( super.newQuery().from( "archive" ) )
            .orderBy( "id" )
            .with( "seed", super.newQuery().from( "items" ) )
            .returning( "id" )
            .addUpdate( { active: true } );
        return seeded;
    }

}
