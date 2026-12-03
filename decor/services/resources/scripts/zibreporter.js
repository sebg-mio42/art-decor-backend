function flip(obj) {
    var id = obj.getAttribute("data-id");
    var rows = document.getElementsByTagName("tr");
    //alert("Id " + id + " has " + rows.length + rows);
    for (var i = 0; i < rows.length; i++) {
        var row = rows[i];
        if (row.getAttribute("data-parent-id") == id) {
            if (row.style.display == 'none') {
                row.style.display = 'table-row';
            } else {
                row.style.display = 'none';
            }
            /*for (var j = 0; j < row.childNodes.length; j++) {
                var rowchild = row.childNodes[j];
                if (rowchild.nodeType == 1) {
                    if (rowchild.style.display == 'none') {
                        rowchild.style.display = 'table-cell';
                    } else {
                        rowchild.style.display = 'none';
                    }
                }
            }*/
        }
    }
    if (obj.childNodes[1].textContent == '▶') {
        obj.childNodes[1].textContent = '▼';
    } else {
        obj.childNodes[1].textContent = '▶';
    }
}