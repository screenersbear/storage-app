namespace Clearance.Core;

/// <summary>What a node in the scan tree stands for.</summary>
public enum NodeKind
{
    /// <summary>A folder. Its sizes are the sum of everything inside it.</summary>
    Folder,
    /// <summary>A single file big enough to get its own tile.</summary>
    File,
    /// <summary>All the files in one folder too small to show one by one.</summary>
    SmallFiles,
}

/// <summary>
/// One folder, one big file, or the bundle of small files in a folder.
/// Sizes are bytes. Allocated is the space it takes on disk (what Explorer
/// calls "size on disk"); Size is its length.
/// </summary>
public sealed class Node
{
    readonly List<Node> children = new();

    public Node(string name, NodeKind kind) { Name = name; Kind = kind; }

    public string Name { get; }
    public NodeKind Kind { get; }
    public Node? Parent { get; private set; }
    public IReadOnlyList<Node> Children => children;

    public long Size { get; set; }
    public long Allocated { get; set; }
    /// <summary>Files and folders inside, like Explorer's count. For a bundle, the files in it.</summary>
    public long ItemCount { get; set; }
    /// <summary>Last write time when scanned.</summary>
    public DateTime Modified { get; set; }
    /// <summary>False when the folder couldn't be read, usually for lack of access.</summary>
    public bool IsReadable { get; set; } = true;

    public bool IsFolder => Kind == NodeKind.Folder;

    /// <summary>The full path. The root node's name is its own full path.</summary>
    public string Path
    {
        get
        {
            if (Parent == null) return Name;
            var parentPath = Parent.Path;
            return Kind == NodeKind.SmallFiles ? parentPath : PathText.Join(parentPath, Name);
        }
    }

    /// <summary>How many steps below the root this node sits.</summary>
    public int Depth
    {
        get { var count = 0; for (var n = Parent; n != null; n = n.Parent) count++; return count; }
    }

    public void SetChildren(IEnumerable<Node> nodes)
    {
        foreach (var old in children) old.Parent = null;
        children.Clear();
        foreach (var node in nodes) AddChild(node);
    }

    public void AddChild(Node node) { node.Parent = this; children.Add(node); }

    public void RemoveChild(Node node)
    {
        if (children.Remove(node)) node.Parent = null;
    }

    public Node? Child(string name) =>
        children.FirstOrDefault(c => c.Kind != NodeKind.SmallFiles && string.Equals(c.Name, name, PathText.Compare));

    /// <summary>Children from biggest to smallest on disk.</summary>
    public List<Node> ChildrenBySize() =>
        children.OrderByDescending(c => c.Allocated).ThenBy(c => c.Name, StringComparer.Ordinal).ToList();

    /// <summary>Adds up this folder's totals from its direct children.</summary>
    public void RecomputeTotals()
    {
        if (Kind != NodeKind.Folder) return;
        long size = 0, allocated = 0, items = 0;
        foreach (var child in children)
        {
            size += child.Size;
            allocated += child.Allocated;
            items += child.Kind switch
            {
                NodeKind.Folder => 1 + child.ItemCount,
                NodeKind.File => 1,
                _ => child.ItemCount,
            };
        }
        Size = size; Allocated = allocated; ItemCount = items;
    }

    /// <summary>Recomputes totals from this node up to the root.</summary>
    public void RecomputeTotalsUpward()
    {
        for (Node? n = this; n != null; n = n.Parent) n.RecomputeTotals();
    }

    /// <summary>Finds the node at a path below (or equal to) this one.</summary>
    public Node? Find(string target)
    {
        var own = Path;
        if (PathText.Same(target, own)) return this;
        if (!PathText.IsInside(target, own)) return null;
        Node node = this;
        foreach (var part in PathText.PartsBelow(target, own))
        {
            var next = node.Child(part);
            if (next == null) return null;
            node = next;
        }
        return node;
    }

    /// <summary>Visits this node and everything below it, depth first.</summary>
    public void ForEach(Action<Node> body)
    {
        var stack = new Stack<Node>();
        stack.Push(this);
        while (stack.Count > 0)
        {
            var node = stack.Pop();
            body(node);
            for (var i = node.children.Count - 1; i >= 0; i--) stack.Push(node.children[i]);
        }
    }
}
