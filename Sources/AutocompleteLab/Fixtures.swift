import Foundation

nonisolated struct Example: Identifiable {
    let id: String
    let group: String
    let text: String
    let expected: String?
}

nonisolated enum Fixtures {
    static let catalog = Catalog([
        entry("p-atlas-index", .page, "Atlas", "General index and current status of the Atlas project.", ["Atlas Index"]),
        entry("p-atlas-ios", .page, "Atlas iOS", "Native iOS client, App Store submission and TestFlight releases.", ["Atlas Mobile"]),
        entry("p-atlas-android", .page, "Atlas Android", "Android client, Gradle builds, R8 and Play Console releases."),
        entry("p-atlas-api", .page, "Atlas API", "Server endpoints, OAuth callbacks, request limits and OpenAPI."),
        entry("p-atlas-migration", .page, "Atlas 数据迁移", "PostgreSQL schema changes, table backfills and migration rollback."),
        entry("p-infra-build", .page, "Build Infrastructure", "CI runners, compiler caches and flaky pipelines.", ["CI Platform"]),
        entry("p-weekly", .page, "Weekly Review", "Friday review of accomplishments, blockers and next steps.", ["周复盘"]),
        entry("p-weekly-plan", .page, "Weekly Planning", "Monday list of priorities and schedule for the upcoming week."),
        entry("p-zh-team", .page, "团队周会", "Team agenda, attendance and meeting notes."),
        entry("p-zh-design", .page, "设计评审", "Design critiques, flows and accessibility reviews."),
        entry("p-zh-report", .page, "差旅报销", "Business travel receipts, reimbursement and expense policy."),
        entry("p-perf", .page, "Performance Baseline", "Startup timing, render latency, memory budgets and profiling."),
        entry("t-inbox", .tag, "inbox", "Unsorted notes waiting to be triaged."),
        entry("t-bug", .tag, "bug", "An observed software defect with reproducible symptoms."),
        entry("t-bugfix", .tag, "bugfix", "An implemented fix for a previously identified bug."),
        entry("t-review", .tag, "review", "Notes about recurring reflection or general review.", ["retrospective"]),
        entry("t-review-code", .tag, "review-code", "Code change awaiting a technical review by collaborators."),
        entry("t-review-design", .tag, "review-design", "A design proposal awaiting visual or interaction review."),
        entry("t-research", .tag, "research", "Questions, experiments and discovery notes."),
        entry("t-waiting", .tag, "waiting", "Work blocked while a response or external dependency is pending."),
        entry("t-archived", .tag, "archived", "Historical material that has been closed and stored."),
        entry("t-zh-reading", .tag, "读书笔记", "Book excerpts, ideas and reading observations."),
        entry("t-zh-travel", .tag, "出差记录", "Notes about business travel, visas and itineraries."),
        entry("t-release-notes", .tag, "release notes", "User-facing changelog and announcement draft."),
        entry("o-alice-chen", .object, "Alice Chen", "Person. Mobile and iOS engineer who owns signing and TestFlight.", ["陈爱丽"]),
        entry("o-alice-wang", .object, "Alice Wang", "Person. Finance partner who approves budgets and reimbursement.", ["王爱丽"]),
        entry("o-alex-kim", .object, "Alex Kim", "Person. Security engineer who reviews OAuth and threat models."),
        entry("o-alex-li", .object, "Alex Li", "Person. Designer responsible for interface layout and visual critiques."),
        entry("o-cli", .object, "Atlas CLI", "Software tool for scripting administrative actions from the terminal.", ["atlasctl"]),
        entry("o-compass", .object, "Compass", "Project. Search relevance, embeddings and retrieval ranking."),
        entry("o-connector", .object, "Connector", "Project. Sync connectors that import entries from external services."),
        entry("o-orbit-backend", .object, "Orbit Backend", "Project. Background jobs, database and event processing."),
        entry("o-orbit-mobile", .object, "Orbit Mobile", "Project. Client for mobile devices. Handles offline UI and navigation."),
        entry("o-zh-zhang", .object, "张小满", "Person. Android developer responsible for Gradle and R8 builds."),
        entry("o-zh-zhou", .object, "周小宇", "Person. Coordinates onboarding and hiring interviews."),
        entry("o-zh-library", .object, "知识库迁移", "Project. Move notes and references to a new graph."),
    ])

    static let groups = ["页面", "标签", "对象", "无建议"]

    static let examples = [
        example("01", "页面", "会前打开团队周会的议程", "p-zh-team"),
        example("02", "页面", "把这条性能数据加到 Performance Baseline", "p-perf"),
        example("03", "页面", "参照设计评审里记录的无障碍要求", "p-zh-design"),
        example("04", "页面", "Read the Atlas API documentation for OAuth callback limits", "p-atlas-api"),
        example("05", "页面", "周五参考之前的周复盘", "p-weekly"),
        example("06", "页面", "到 Build Infrastructure 查一下 CI runner 的缓存", "p-infra-build"),
        example("07", "标签", "这段读书摘录归到读书笔记", "t-zh-reading"),
        example("08", "标签", "这条先放收件箱，等以后分类", "t-inbox"),
        example("09", "标签", "Label this note waiting because the approval is still pending", "t-waiting"),
        example("10", "标签", "这个崩溃能稳定复现，给这条记录打上缺陷标签", "t-bug"),
        example("11", "标签", "给暂时关闭的旧流程加归档标签", "t-archived"),
        example("12", "标签", "Categorize this draft as release notes for the customer-facing changelog", "t-release-notes"),
        example("13", "对象", "出差发票和预算找 Alice", "o-alice-wang"),
        example("14", "对象", "iOS 签名证书要续期，联系人是 Alice", "o-alice-chen"),
        example("15", "对象", "Ask Alex to review the threat model and OAuth risk", "o-alex-kim"),
        example("16", "对象", "找负责原型和视觉交互的 Alex", "o-alex-li"),
        example("17", "对象", "用终端里的 atlasctl 执行这项管理任务", "o-cli"),
        example("18", "对象", "Ask the mobile owner from Orbit about offline navigation", "o-orbit-mobile"),
        example("19", "无建议", "联系一下 Alice", nil),
        example("20", "无建议", "早上出门，天气挺好", nil),
        example("21", "无建议", "今天测试了新版本，晚饭吃面", nil),
        example("22", "无建议", "看一下 Solar Audit 专用页面", nil),
        example("23", "无建议", "请联系新来的财务同事 Mira Patel", nil),
        example("24", "无建议", "我们还没决定该看哪份 Atlas 文档", nil),
        example("25", "无建议", "周末我想读读书，下午出去走走", nil),
        example("26", "无建议", "给这条记录新建一个合规专用标签", nil),
    ]

    static let validation = [
        example("h01", "页面", "把周会的 agenda 打开，确认出席名单", "p-zh-team"),
        example("h02", "页面", "Please open the Weekly Review before the Friday retro", "p-weekly"),
        example("h03", "页面", "用 Atlas API 的接口文档核对回调限制", "p-atlas-api"),
        example("h04", "标签", "Tagged for review-code once the diff is ready", "t-review-code"),
        example("h05", "标签", "这条内容属于等待审批，请标记为 waiting", "t-waiting"),
        example("h06", "标签", "请把这条读书摘录分类到读书笔记", "t-zh-reading"),
        example("h07", "对象", "请 Alice 帮忙看本季度的差旅预算", "o-alice-wang"),
        example("h08", "对象", "用 atlasctl 脚本批量检查作业状态", "o-cli"),
        example("h09", "对象", "Ask Orbit’s client owner about mobile offline mode", "o-orbit-mobile"),
        example("h10", "无建议", "Atlas iOS 的证书已经修复，明天休假", nil),
        example("h11", "无建议", "Alice Chen 和 Alice Wang 都可以，先别找人", nil),
        example("h12", "无建议", "请找新来的 Alice Park 对接预算", nil),
        example("h13", "无建议", "说到 Weekly Review，我发现这个名字好长", nil),
        example("h14", "无建议", "我查完 Atlas 了，别再帮我打开它", nil),
        example("h15", "无建议", "现在还不确定是找设计还是安全团队的 Alex", nil),
        example("h16", "无建议", "这段先记下，今天去了图书馆", nil),
    ]

    private static func entry(_ id: String, _ kind: Kind, _ name: String, _ description: String, _ aliases: [String] = []) -> Entry {
        Entry(id: id, kind: kind, name: name, description: description, aliases: aliases)
    }

    private static func example(_ id: String, _ group: String, _ text: String, _ expected: String?) -> Example {
        Example(id: id, group: group, text: text, expected: expected)
    }
}
